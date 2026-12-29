#!/usr/bin/env python3
"""Make the trailer from the running game: film each shot of an edit list, then cut them together.

  tools/media/trailer.py film WORK_DIR [SHOT ...]    films what is missing, or the shots named
  tools/media/trailer.py cut WORK_DIR OUT.mp4        joins them with music and voices

The edit list is tools/media/trailer.json. Every shot is a stretch of a chapter as the autopilot
plays it, in seconds after its checkpoint, with the sound of the game. Runs are repeatable, so
`tools/qa/film.sh` finds the seconds. GODOT names a Godot that can draw; a shot costs minutes
without a graphics card.
"""
import json
import os
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
PLAN = json.loads((ROOT / "tools/media/trailer.json").read_text())
FPS, SIZE = PLAN["fps"], PLAN["size"]
RATE = 48000


def film(work: pathlib.Path, wanted: list[str]) -> None:
    for shot in PLAN["shots"]:
        clip = work / f"{shot['id']}.avi"
        if (wanted and shot["id"] not in wanted) or (not wanted and (work / f"{shot['id']}.json").exists()):
            continue
        settings = {"interface.subtitles": "false", "interface.hints": "false", **PLAN["settings"], **shot.get("settings", {})}
        command = [
            *os.environ.get("GODOT", "godot").split(), "--path", str(ROOT), "--write-movie", str(clip),
            "--fixed-fps", str(FPS), "--resolution", SIZE, "--", "--autoplay", "--watch",
            f"--chapter={shot['chapter']}", f"--movie={shot['from']},{shot['until']}",
            *([f"--checkpoint={shot['checkpoint']}"] if shot.get("checkpoint") else []),
            *([f"--manner={shot['manner']}"] if shot.get("manner") else []),
            *(word for key, value in settings.items() for word in ("--set", f"{key}={value}")),
        ]
        print(f"filming {shot['id']}", flush=True)
        done = subprocess.run(command, capture_output=True, text=True)
        frames = re.search(r"^MOVIE (\[.*\])$", done.stdout, re.M)
        if not frames:
            sys.exit(f"{shot['id']} was not filmed:\n{done.stdout[-1500:]}{done.stderr[-1500:]}")
        (work / f"{shot['id']}.json").write_text(frames[1])


def cut(work: pathlib.Path, target: pathlib.Path) -> None:
    inputs, chains, joined = [], [], ""
    clock = 0.0
    starts = {}
    for index, shot in enumerate(PLAN["shots"]):
        first, last = json.loads((work / f"{shot['id']}.json").read_text())
        start, long = first / FPS, (last - first) / FPS
        starts[shot["id"]] = clock
        inputs += ["-ss", f"{start:.4f}", "-t", f"{long:.4f}", "-i", str(work / f"{shot['id']}.avi")]
        rise, fall = shot.get("fade", [0, 0])
        fades = (f",fade=in:0:d={rise}" if rise else "") + (f",fade=out:st={long - fall:.3f}:d={fall}" if fall else "")
        chains.append(f"[{index}:v]fps={FPS},format=yuv420p,setsar=1{fades}[v{index}]")
        soft = min(0.12, long / 4)
        chains.append(
            f"[{index}:a]aresample={RATE},volume={shot.get('sound', 1.0)},afade=in:d={max(rise, soft)},"
            f"afade=out:st={long - max(fall, soft):.3f}:d={max(fall, soft)}[a{index}]"
        )
        joined += f"[v{index}][a{index}]"
        clock += long
    count = len(PLAN["shots"])
    chains.append(f"{joined}concat=n={count}:v=1:a=1[whole][game]")
    chains.append(f"[whole]scale={SIZE.replace('x', ':')}:flags=lanczos[picture]")
    layers = "[game]"
    for number, sound in enumerate(PLAN["sounds"]):
        slot = count + number
        file = sound["file"] if "file" in sound else f"assets/audio/voice/{sound['voice']}.ogg"
        inputs += ["-ss", str(sound.get("from", 0)), *(["-t", str(sound["long"])] if "long" in sound else []), "-i", str(ROOT / file)]
        at = starts[sound["shot"]] + sound.get("at", 0.0) if "shot" in sound else sound["at"]
        fade = f",afade=in:d={sound['rise']}" if sound.get("rise") else ""
        if sound.get("fall"):
            fade += f",afade=out:st={sound['long'] - sound['fall']:.3f}:d={sound['fall']}"
        chains.append(
            f"[{slot}:a]aresample={RATE},aformat=channel_layouts=stereo,volume={sound.get('volume', 1.0)}{fade},"
            f"adelay={round(at * 1000)}:all=1[s{number}]"
        )
        layers += f"[s{number}]"
    chains.append(
        f"{layers}amix=inputs={1 + len(PLAN['sounds'])}:normalize=0:duration=first,"
        f"loudnorm=I=-16:TP=-1.5:LRA=11,aresample={RATE}[sound]"
    )
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", ";".join(chains), "-map", "[picture]", "-map", "[sound]",
         "-c:v", "libx264", "-preset", "medium", "-b:v", "2600k", "-maxrate", "5M", "-bufsize", "8M", "-movflags", "+faststart", "-c:a", "aac", "-b:a", "192k",
         "-map_metadata", "-1", str(target)], check=True)
    print(f"{target}: {clock:.1f} s")


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in ("film", "cut"):
        sys.exit(__doc__)
    folder = pathlib.Path(sys.argv[2])
    folder.mkdir(parents=True, exist_ok=True)
    if sys.argv[1] == "film":
        film(folder, sys.argv[3:])
    else:
        cut(folder, pathlib.Path(sys.argv[3]))
