#!/usr/bin/env python3
"""Everything about the audio that can be measured. Nobody who made it could hear it, so this is the ear.

    check.py [music] [sfx] [ambience] [voice] [score]      all of them if none is named
    check.py voice --listen                                also transcribe every finished line (slow)

Exits with 1 if something is wrong. `score` needs the sample index and reads the compositions themselves.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np

from lib.core import REPO, SR, bandpass, db, follow, highpass, load, loudness, mono, n, to_db, true_peak
from lib.score import BAR, WORD

A = REPO / "assets" / "audio"
D = REPO / "data" / "audio"
BUDGET_MB = 250
DUCK_DB = -11.5  # what the side chain in bus_layout.tres takes off the music while somebody speaks
CLEAR_DB = 9.0
bad: list[str] = []


def fail(where, what):
    bad.append(f"{where}: {what}")
    print(f"  !! {where}: {what}")


def band(x):
    return bandpass(mono(x), 300, 4000)


def windows_db(x, seconds=0.4):
    k = n(seconds)
    m = len(x) // k
    return to_db(np.sqrt((x[: m * k].reshape(m, k) ** 2).mean(axis=1)))


def seam(x, grid=None) -> tuple[float, float]:
    """How much the loop point stands out: the jump in the wave against its usual step, and the change of
    colour against the usual one (for music: against its other bar lines, where notes begin as well)."""
    m = mono(x)
    usual = np.percentile(np.abs(np.diff(m)), 99.5) + 1e-9
    jump = abs(float(m[0] - m[-1])) / usual
    size, hop = 2048, 512

    def flux(w):
        fr = np.stack([w[i : i + size] * np.hanning(size) for i in range(0, len(w) - size, hop)])
        return np.abs(np.diff(np.log(np.abs(np.fft.rfft(fr))[:, 2:400] + 1e-3), axis=0)).mean(axis=1)

    k = n(0.12)
    here = flux(np.concatenate([m[-k:], m[:k]])).max()
    if grid:
        other = [flux(m[n(t) - k : n(t) + k]).max() for t in np.arange(grid, len(m) / SR - grid / 2, grid)]
        return jump, float(here / max(np.max(other), 1e-3))
    f = flux(np.concatenate([m[-n(1.5) :], m[: n(1.5)]]))
    return jump, float(here / np.percentile(f, 95))


def onsets(x, floor=0.2):
    """Times of attacks: peaks in the rise of the envelope, at least 0.2 s apart."""
    x = np.concatenate([np.zeros(n(0.1), np.float32), mono(x)])
    e = follow(x, 24)
    step = n(0.012)
    d = np.maximum(e[step:] - e[:-step], 0)
    top, out = d.max(), []
    for i in np.argsort(d[:: n(0.002)])[::-1] * n(0.002):
        if d[i] < floor * top:
            break
        t = i / SR - 0.1 + 0.006
        if all(abs(t - o) > 0.2 for o in out):
            out.append(t)
    return [round(float(t), 3) for t in sorted(out)]


def voice_level() -> float:
    """Loudness of our speech between 300 Hz and 4 kHz while somebody is actually speaking."""
    v = []
    for f in sorted((A / "voice").glob("ch*.ogg"))[::12]:
        w = windows_db(band(load(f)), 0.2)
        v.append(np.median(w[w > w.max() - 18]))
    return float(np.median(v)) if v else -23.0


def music(_):
    cues = json.loads((D / "music.json").read_text())["cues"]
    speech = voice_level()
    for id in sorted(asked_for()["music"] - set(cues)):
        fail(id, "the game asks for this cue and it does not exist")
    print(f"music: {len(cues)} cues; speech sits at {speech:.1f} dB in its band")
    for id, c in cues.items():
        xs = {l["id"]: load(A / "music" / l["file"]) for l in c["layers"] if (A / "music" / l["file"]).exists()}
        if len(xs) < len(c["layers"]):
            fail(id, "a stem is missing")
            continue
        if len({len(x) for x in xs.values()}) > 1:
            fail(id, f"stems differ in length: {[len(x) for x in xs.values()]}")
            continue
        if c["loop"] and len(next(iter(xs.values()))) != n(c["bars"] * BAR):
            fail(id, "the loop is not a whole number of bars")
        full = sum(xs.values())
        pk, lu = true_peak(full), loudness(full)
        if pk > 1.5:
            fail(id, f"all stems together peak at {pk:.1f} dBTP")
        if not -30 < lu < -12:
            fail(id, f"{lu:.1f} LUFS")
        note = ""
        if c["loop"]:
            for k, x in xs.items():
                j, f = seam(x, BAR)
                if j > 3.0 or f > 1.6:
                    fail(f"{id}/{k}", f"the seam can be heard (jump {j:.1f}, colour {f:.1f})")
        w = windows_db(band(full)) + DUCK_DB
        clear = speech - float(np.percentile(w, 90))
        if clear < CLEAR_DB:
            note = "  (crowds the voice with every stem at once)"
        print(f"  {id:14s} {len(full) / SR:6.1f} s  {lu:6.1f} LUFS  {pk:5.1f} dBTP  speech clear by {clear:4.1f} dB{note}")


def asked_for() -> dict[str, set]:
    """Every id that the game names in Audio calls and exported sound names."""
    got = {"sfx": set(), "music": set(), "ambience": set()}
    for f in [*(REPO / "src").rglob("*.gd"), *(REPO / "src").rglob("*.tscn"), *(REPO / "data").rglob("*.tres")]:
        t = f.read_text(errors="ignore")
        for m in re.finditer(r'Audio\.(sfx|loop|music|ambience)\(\s*&?"([a-z0-9_]+)"', t):
            got["sfx" if m[1] in ("sfx", "loop") else m[1]].add(m[2])
        for m in re.finditer(r'^(?:\w*sound\w*|call_sound)\s*=\s*&"([a-z0-9_]+)"', t, re.M):
            got["sfx"].add(m[1])
        # Creatures speak through helpers of their own: any name that begins like one of theirs counts.
        if "creatures" in f.parts or "companion" in f.parts:
            for m in re.finditer(r'(?:voice|cry|say|sound|sfx)\w*\(\s*&"([a-z0-9_]+)"', t):
                got["sfx"].add(m[1])
        for m in re.finditer(r'Audio\.sfx\(\s*&"([a-z0-9_]+)" if [^)]*? else &"([a-z0-9_]+)"', t):
            got["sfx"] |= {m[1], m[2]}
    return got


def sfx(_):
    data = json.loads((D / "sfx.json").read_text())
    files = {}
    for f in sorted((A / "sfx").glob("*.ogg")):
        id, k = f.stem.rsplit("_", 1)
        files.setdefault(id, []).append(f)
    print(f"sfx: {len(files)} sounds, {sum(map(len, files.values()))} files")
    for id in sorted(asked_for()["sfx"] - set(files)):
        fail(id, "the game asks for it and it does not exist")
    texts = {}
    for f in (REPO / "data" / "text").glob("*.json"):
        texts |= json.loads(f.read_text())
    for id, fs in files.items():
        g = data.get(id, {})
        cap = g.get("caption")
        if cap and cap not in texts:
            fail(id, f"no text for its caption {cap}")
        for f in fs:
            x = load(f)
            m = np.abs(mono(x))
            pk = to_db(m.max())
            if pk > -0.2 or pk < -30:
                fail(f.stem, f"peak {pk:.1f} dB")
            if abs(float(mono(x).mean())) > 0.01:
                fail(f.stem, "offset from zero")
            if g.get("loop"):
                j, c = seam(x)
                if j > 3.0:
                    fail(f.stem, f"the seam can be heard (jump {j:.1f}, colour {c:.1f})")
            elif m[-n(0.002) :].max() > 0.02 * m.max() + 1e-4 and len(x) > n(0.1):
                fail(f.stem, "ends in a click")
    # The Word must be in time wherever it is a single file.
    want = {"word_true": [t for t, _ in WORD], "word_hollow": [0, 0.9, 1.8], "word_stumbling": [0, 0.9, 1.2, 1.5, 1.8], "stone_word": [t for t, _ in WORD],
            "stone_word_far": [t for t, _ in WORD]}
    for id, beats in want.items():
        if id in files:
            got = onsets(highpass(mono(load(files[id][0])), 350), 0.12)
            if len(got) != len(beats) or max(abs(a - b) for a, b in zip(got, beats)) > 0.025:
                fail(id, f"beats at {got}, not {beats}")


def ambience(_):
    fs = sorted((A / "ambience").glob("*.ogg"))
    print(f"ambience: {len(fs)} beds")
    for id in sorted(asked_for()["ambience"] - {f.stem for f in fs}):
        fail(id, "the game asks for it and it does not exist")
    for f in fs:
        x = load(f)
        j, c = seam(x)
        if j > 3.0 or c > 2.2:
            fail(f.stem, f"the seam can be heard (jump {j:.1f}, colour {c:.1f})")
        print(f"  {f.stem:14s} {len(x) / SR:5.1f} s  {loudness(x):6.1f} LUFS  {true_peak(x):5.1f} dBTP")


def voice(args):
    from voice.batch import lines, load_takes, pieces
    from voice.measure import judge, plain

    rows = lines()
    have = {f.stem for f in (A / "voice").glob("*.ogg")}
    miss = {}
    for r in rows:
        if r["id"] not in have:
            miss.setdefault(r["kind"], []).append(r["id"])
    print(f"voice: {len(have)} files; missing {({k: len(v) for k, v in miss.items()})}")
    for r in rows:
        if r["id"] not in have:
            continue
        x = load(A / "voice" / f"{r['id']}.ogg")
        lu = loudness(x)
        if abs(lu + 19) > 1.6 and len(mono(x)) > n(1.4):  # shorter than that, loudness means little
            fail(r["id"], f"{lu:.1f} LUFS")
        if true_peak(x) > -0.5:
            fail(r["id"], f"peak {true_peak(x):.1f} dBTP")
        if "--listen" in args and r["kind"] != "records":
            want = r["text"]
            m = judge(mono(x), SR, want)
            if m["match"] < 0.9 and len(plain(want).split()) > 2:
                fail(r["id"], f"heard '{m['said']}' (match {m['match']})")


def score(_):
    """Nothing but `ending` may quote the true end of the tune, in any key, in any instrument."""
    from lib import choir, synth
    from score import cues, theme as T
    from lib.score import parse

    silent = np.zeros((SR, 2), np.float32)
    choir.section = lambda notes, part, count, seconds, *a, **k: (seen.append([(p, d) for _, d, p, *_ in notes]), np.zeros((n(seconds), 2), np.float32))[1]
    choir.sing = lambda notes, *a, **k: (seen.append([(p, d) for _, d, p, *_ in notes]), np.zeros(SR, np.float32))[1]
    synth.stretch = synth.drone = synth.bowed_metal = lambda *a, **k: silent + 1e-3

    def steps(text):
        ps = [p[0] for _, _, p, _, _ in parse(text)[0]]
        return [round(b - a) for a, b in zip(ps, ps[1:])]

    # The step past the stop and what follows it: enough notes to be recognised.
    secret = steps(" ".join(T.TRUE[:2]))
    for id, make in cues().items():
        seen: list = []
        globals()["seen"] = seen
        try:
            c = make()
        except Exception as e:
            fail(id, f"does not build: {e}")
            continue
        runs = [[p for p, _ in s] for s in seen]
        for t in c.tracks:
            if t.stem not in c.layers:
                fail(id, f"stem {t.stem} has no layer")
            for at, length in t.spans:
                if at + length > c.bars * 4 + 0.01:
                    fail(id, f"{t.inst} runs to bar {(at + length) / 4:g} of {c.bars}")
            runs.append([max(e["ps"]) for e in sorted(t.events, key=lambda e: e["at"])])
        if id == "ending":
            continue
        for r in runs:
            d = [round(b - a) for a, b in zip(r, r[1:])]
            if any(d[i : i + len(secret)] == secret for i in range(len(d))):
                fail(id, "gives away the end of the tune")
    print("score: read")


def main():
    parts = {"score": score, "music": music, "sfx": sfx, "ambience": ambience, "voice": voice}
    names = [a for a in sys.argv[1:] if a in parts] or list(parts)
    for p in names:
        parts[p](sys.argv[1:])
    size = sum(f.stat().st_size for f in A.rglob("*.ogg")) / 1e6
    print(f"size: {size:.0f} MB of {BUDGET_MB}")
    if size > BUDGET_MB:
        fail("size", f"{size:.0f} MB")
    print("OK" if not bad else f"{len(bad)} problems")
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()
