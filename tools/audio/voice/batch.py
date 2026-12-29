#!/usr/bin/env python3
"""Speak the script. Safe to stop at any moment and to start again: every take is kept, with its marks.

Two engines share the work. ZONOS3 speaks everything: quick, exact, always the same person. VoxCPM2
takes written directions, so it then plays the lines that need acting (`key` in directions.json).

    batch.py render [--minutes 15] [--engine zonos3|voxcpm2, which goes first] [--only story|barks|records] [ID ... [--again]]
    batch.py choose [ID ...]        pick the best take of each line, finish it, write assets/audio/voice
    batch.py report                 what is done, what is weak, what is missing
"""

from __future__ import annotations

import json
import re
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import numpy as np
import soundfile as sf

from lib.core import CACHE, REPO, db, follow, save_ogg, to_db, true_peak
from voice.engine import Engine
from voice.measure import judge, plain

HERE = Path(__file__).parent
CAST = json.loads((HERE / "cast.json").read_text())
NOTES = json.loads((HERE / "directions.json").read_text())
SAY = json.loads((REPO / "tools" / "story" / "pronunciation.json").read_text())
TAKES = CACHE / "voice" / "takes"
REFS = CACHE / "voice" / "refs"
OUT = REPO / "assets" / "audio" / "voice"
# In the order of the story.
ORDER = ("prologue", "redoubt", "circle", "house", "gorge", "lesser", "homeward", "last_mile", "last_road")


def lines() -> list[dict]:
    out = []
    for chapter in ORDER:
        for r in json.loads((REPO / "data" / "script" / f"{chapter}.json").read_text()):
            out.append({**r, "kind": "story"})
    out += [{**r, "kind": "barks"} for r in json.loads((REPO / "data" / "script" / "barks.json").read_text())]
    out += [{**r, "kind": "records"} for r in json.loads((REPO / "data" / "codex" / "records.json").read_text())]
    return [r for r in out if not r.get("silent") and r["speaker"] in CAST]


def words(r) -> str:
    """What the engine is given to say."""
    s = NOTES["say"].get(r["id"]) or r.get("say") or r["text"]
    for a, b in SAY.items():
        s = s.replace(a, b)
    # Respellings are for reading aloud; capitals would be shouted or spelled out.
    s = re.sub(r"\b([A-Z]{2,})(?=-|\b)", lambda m: m[1].lower(), s)
    return s


def direction(r) -> str:
    c = CAST[r["speaker"]]
    # A written direction stands alone: "dry, unhurried" would only argue with "shouting".
    if r["id"] in NOTES["feel"]:
        return NOTES["feel"][r["id"]]
    if r.get("set") in NOTES["sets"] and not r["set"].startswith("talk_"):
        return NOTES["sets"][r["set"]]
    if r["kind"] == "records":
        return f"{c['base']}, reading aloud slowly, {first(r['feel'])}"
    return f"{c['base']}, {first(r.get('feel') or '')}".rstrip(", ")


def first(feel: str) -> str:
    """The first sentence of the writer's note is nearly always the reading; the rest is staging."""
    s = re.split(r"(?<=[.!?])\s", feel.strip())[0].rstrip(".!?").strip()
    return s[:1].lower() + s[1:]


def pieces(r) -> list[str]:
    """Records are long: speak them in breaths, at semicolons and full stops, 90 to 260 letters each."""
    s = words(r)
    if r["kind"] != "records":
        return [s]
    out, cur = [], ""
    for part in re.split(r"(?<=[;.:])\s+", s):
        if cur and len(cur) + len(part) > 240:
            out.append(cur)
            cur = part
        else:
            cur = f"{cur} {part}".strip()
    return out + [cur] if cur else out


def marks(r, k, m) -> float:
    """Higher is better. Wrong words are fatal; everything else is taste."""
    c = CAST[r["speaker"]]
    lo, hi = c["hz"]
    s = 10 * (m["match"] - 1) * (3 if m["match"] < 0.93 else 1)
    if m["hz"]:
        s -= 5 * max(0, lo * 0.9 - m["hz"], m["hz"] - hi * 1.18) / hi
    s -= 0.7 * max(0, c["wps"][0] * 0.75 - m["wps"], m["wps"] - c["wps"][1] * 1.15)
    s -= 0.5 * max(0, m["gap"] - (1.4 if len(re.findall(r"[.?!]", words(r))) > 1 else 0.6))
    s -= 0.25 * max(0, m["click"] - 4)
    s += 0.05 * min(m["semis"], 9) + 0.6 * m["sure"]
    # A line that needs acting goes to the engine that can act, unless it stumbled.
    s += 0.8 * (m.get("engine") == "voxcpm2" and acted(r))
    return s + 6.0 * min(0.0, m.get("same", 0.6) - 0.40) * (len(words(r).split()) > 4)


def acted(r) -> bool:
    """Lines for VoxCPM2: those that need acting, and the very short ones, which ZONOS3 swallows."""
    return r["id"] in NOTES["key"] or (r["kind"] != "records" and len(r["text"].split()) <= 3)


def wanted(r, engine) -> int:
    if engine == "voxcpm2":
        return 3 if r["id"] in NOTES["ten"] else 1 if acted(r) else 0
    return 1


def manner(r) -> dict:
    """The only two directions that ZONOS3 understands: how fast, and how loud the speaker is speaking."""
    d = direction(r)
    soft = -34.0 if re.search(r"whisper|barely|faint|inaudible|breath,|hushed|hardly|very quiet", d) else -28.0 if r.get("channel") in ("thought", "record") or "quiet" in d else None
    loud = -10.0 if re.search(r"shout|bellow|loud|top of|crying out|fierce", d) else None
    return {"speed": CAST[r["speaker"]]["speed"] * (0.9 if r["kind"] == "records" or "slow" in d else 1.0), **({"loudness": loud or soft} if loud or soft else {})}


def good(r, rows) -> list:
    return [x for x in rows if x["m"]["match"] >= 0.96 and marks(r, 0, x["m"]) > 0.0]


def load_takes(r, k) -> list[dict]:
    # The last scene repeats the first: the same take, in another room.
    f = TAKES / f"{NOTES['same_take'].get(r['id'], r['id'])}.{k}.json"
    return json.loads(f.read_text()) if f.exists() else []


def ids_in(a) -> set[str]:
    return {x for x in a[1:] if re.match(r"^(ch\d|rec_|[a-z_]+_\d\d$)", x)}


def render(a):
    minutes = float(a[a.index("--minutes") + 1]) if "--minutes" in a else 1e9
    engine = a[a.index("--engine") + 1] if "--engine" in a else "zonos3"
    only = a[a.index("--only") + 1] if "--only" in a else None
    again = "--again" in a and bool(ids_in(a))
    ids = ids_in(a)
    t0 = time.time()
    from voice.speaker import alike, embed

    TAKES.mkdir(parents=True, exist_ok=True)
    jobs = []
    # When the engine that was asked for has nothing left to do, the other one takes its share.
    for engine in (engine, "voxcpm2" if engine == "zonos3" else "zonos3"):
        for r in lines():
            if (ids and r["id"] not in ids) or (only and r["kind"] != only) or r["id"] in NOTES["same_take"]:
                continue
            for k, text in enumerate(pieces(r)):
                rows = [x for x in load_takes(r, k) if x["engine"] == engine]
                have, need = len(good(r, rows)), wanted(r, engine)
                if again and engine == "voxcpm2" or have < need and len(rows) < need + 3:
                    jobs.append((have, r, k, text))
        if jobs:
            break
    # One good take of everything before the second take of anything.
    jobs.sort(key=lambda j: j[0])
    print(f"{len(jobs)} to speak", flush=True)
    if not jobs:
        return 3
    refs, tone_of = {}, {}
    for p, c in CAST.items():
        f = REFS / f"{c.get('voice', p)}.wav"
        refs[p] = f.read_bytes()
        tone_of[p] = embed(*sf.read(f, dtype="float32"))
    with Engine(engine, log=TAKES / "server.log") as e:
        for _, r, k, text in jobs:
            if time.time() - t0 > minutes * 60:
                break
            rows = load_takes(r, k)
            seed = 11 + 7 * len(rows) + sum(map(ord, r["id"]))
            limit = int(40 + 5.5 * len(text.split()))
            try:
                if engine == "voxcpm2":
                    x, sr = e.say(f"({direction(r)}){text}", refs[r["speaker"]], seed, 6, n_predict=limit)
                else:
                    x, sr = e.say(text, refs[r["speaker"]], seed, n_predict=3 * limit, **manner(r))
            except Exception as err:
                print(r["id"], "engine:", err, flush=True)
                break
            m = judge(x, sr, text, CAST[r["speaker"]]["hz"])
            m["engine"] = engine
            # Now and then the engine answers with silence. It counts as a take, so that the next seed is tried.
            m["same"] = round(alike(embed(x, sr), tone_of[r["speaker"]]), 2) if abs(x).max() > 1e-3 else 0.0
            name = f"{r['id']}.{k}.{len(rows)}.flac"
            sf.write(TAKES / name, x, sr, subtype="PCM_16")
            rows.append({"file": name, "engine": engine, "seed": seed, "m": m})
            (TAKES / f"{r['id']}.{k}.json").write_text(json.dumps(rows))
            print(f"{r['id']:18s} {k} take {len(rows)}  {marks(r, k, m):5.2f}  match {m['match']:.2f} {m['hz']:.0f} Hz {m['wps']} w/s same {m['same']} {m['seconds']} s | {m['said'][:70]}", flush=True)
    return 0


def until(r, m) -> float | None:
    """Where an interrupted line is cut: at the last word that the subtitle shows."""
    full = plain(words(r)).split()
    shown = len(plain(NOTES["cut"].get(r["id"], r["text"])).split())
    if shown >= len(full) or r["id"] not in NOTES["cut"]:
        return None
    w = m["words"]
    if not w:
        return None
    k = max(0, min(shown, len(w) - 1) - 1 + (len(w) - len(full)))
    end = w[k][2]
    if k + 1 < len(w):
        end = min(end, w[k + 1][1])
    return end - (0.05 if r["id"] == "ch6_450" else 0.0)


def choose(a):
    from voice.post import LEAD, bring, cut_dead, finish, trimmed

    ids = set(a[1:])
    done = 0
    for r in lines():
        if ids and r["id"] not in ids:
            continue
        parts, stamp = [], ""
        for k in range(len(pieces(r))):
            rows = load_takes(r, k)
            if not rows:
                break
            best = max(rows, key=lambda x: marks(r, k, x["m"]) + 99 * (x["file"] == NOTES["pin"].get(r["id"])))
            if best["m"]["match"] < 0.8:
                break
            parts.append(best)
            stamp += best["file"]
        if len(parts) < len(pieces(r)):
            continue
        out = OUT / f"{r['id']}.ogg"
        note = CACHE / "voice" / "done" / f"{r['id']}.txt"
        if out.exists() and note.exists() and note.read_text() == stamp and not ids:
            continue
        ys = []
        for best in parts:
            x, sr = sf.read(TAKES / best["file"], dtype="float32")
            x, m = bring(x, sr), best["m"]
            stop = until(r, m)
            if stop:  # never in the little gap between two words: while she is still sounding
                e = to_db(follow(x, 12))
                loud = np.median(e[e > e.max() - 25]) - 6
                back = [t for t in np.arange(0, 0.2, 0.005) if e[min(len(e) - 1, int((stop - t) * 44100))] > loud]
                stop -= back[0] if back else 0.0
            y = cut_dead(trimmed(x, m["from"], len(x) / 44100), stop - max(0, m["from"] - 0.04)) if stop else trimmed(x, m["from"], m["to"])
            ys.append(y / (np.sqrt(np.mean(y**2)) + 1e-9) * 0.08)
        gap = np.zeros(int(0.38 * 44100), np.float32)
        x = np.concatenate([p for y in ys for p in (y, gap)][:-1])
        if until(r, parts[-1]["m"]):
            # Everything stops with the voice, its room as well.
            y = finish(x, 44100, r["speaker"], r.get("channel", "spoken"), r["id"][:3])
            lead = int(LEAD * 44100) if r.get("channel") == "aether" and r["speaker"] != "false_voice" else 0
            y = y[: len(x) + lead]
            y[-160:] = (y[-160:].T * np.linspace(1, 0, 160)).T
        else:
            y = finish(x, 44100, r["speaker"], r.get("channel", "spoken"), r["id"][:3])
        save_ogg(out, y, 0.42)
        over = true_peak(sf.read(out, dtype="float32")[0]) + 1.0
        if over > 0:  # Vorbis can overshoot a limited peak
            save_ogg(out, y * db(-over - 0.3), 0.42)
        note.parent.mkdir(parents=True, exist_ok=True)
        note.write_text(stamp)
        done += 1
    print(f"{done} lines written")


def report(_):
    n_all, n_ok, secs = {}, {}, 0.0
    weak = []
    for r in lines():
        kind = r["kind"]
        n_all[kind] = n_all.get(kind, 0) + 1
        best = []
        for k in range(len(pieces(r))):
            rows = load_takes(r, k)
            if rows:
                best.append(max((marks(r, k, x["m"]), x["m"]["match"], x["m"]["seconds"]) for x in rows))
        if len(best) == len(pieces(r)):
            n_ok[kind] = n_ok.get(kind, 0) + 1
            secs += sum(b[2] for b in best)
            if min(b[1] for b in best) < 0.96 or min(b[0] for b in best) < 0:
                weak.append((round(min(b[0] for b in best), 2), r["id"]))
    print({k: f"{n_ok.get(k, 0)}/{v}" for k, v in n_all.items()}, f"{secs / 60:.1f} min of speech")
    print("weak:", sorted(weak)[:40])


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in ("render", "choose", "report"):
        raise SystemExit(__doc__)
    sys.exit({"render": render, "choose": choose, "report": report}[sys.argv[1]](sys.argv[1:]))
