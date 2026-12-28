#!/usr/bin/env python3
"""Invent the cast. For each part, several voices are made from its written description and measured;
the best becomes the reference clip that every line is then spoken in. Resumable.

    design.py [part ...] [--takes 4]
"""

from __future__ import annotations

import itertools
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import soundfile as sf

from lib.core import CACHE
from voice.engine import Engine
from voice.measure import judge
from voice.speaker import alike, embed

CAST = json.loads(Path(__file__).with_name("cast.json").read_text())
OUT = CACHE / "voice" / "design"
REFS = CACHE / "voice" / "refs"


def fitness(r, c):
    lo, hi = c["hz"]
    off = max(0, lo - r["hz"], r["hz"] - hi) / ((lo + hi) / 2)
    pace = max(0, c["wps"][0] - r["wps"], r["wps"] - c["wps"][1])
    return 4 * r["match"] - 6 * off - 0.6 * pace + 0.06 * min(r["semis"], 10) - 0.4 * max(0, r["gap"] - 0.9) + 0.5 * r["sure"]


def main():
    a = sys.argv[1:]
    takes = int(a[a.index("--takes") + 1]) if "--takes" in a else 4
    parts = [p for p in a if p in CAST] or [p for p, c in CAST.items() if "design" in c]
    OUT.mkdir(parents=True, exist_ok=True)
    todo = [(p, k) for k in range(takes) for p in parts if not (OUT / f"{p}_{k}.wav").exists()]
    if todo:
        with Engine("voxcpm2", log=OUT / "server.log") as e:
            for p, k in todo:
                c = CAST[p]
                x, sr = e.say(f"({c['design']}){c['audition']}", seed=100 + k, steps=8, n_predict=150)
                sf.write(OUT / f"{p}_{k}.wav", x, sr)
                print(p, k, round(len(x) / sr, 1), "s", flush=True)
    chosen = {}
    REFS.mkdir(parents=True, exist_ok=True)
    for p in parts:
        rows = []
        for f in sorted(OUT.glob(f"{p}_[0-9]*.wav")):
            x, sr = sf.read(f, dtype="float32")
            r = judge(x, sr, CAST[p]["audition"], CAST[p]["hz"])
            rows.append((fitness(r, CAST[p]), f, r))
            print(f"{f.stem:16s} {rows[-1][0]:5.2f}  match {r['match']:.2f}  {r['hz']:.0f} Hz  range {r['semis']:.1f} st  {r['wps']:.1f} w/s  gap {r['gap']:.2f}  sure {r['sure']}", flush=True)
        _, f, r = max(rows, key=lambda t: t[0])
        x, sr = sf.read(f, dtype="float32")
        # About five seconds, ending between two words: every line pays for the length of this clip.
        ends = [b for _, _, b in r["words"] if 3.6 <= b <= 5.6] or [r["to"]]
        x = x[int(r["from"] * sr) : int((ends[-1] + 0.12) * sr)]
        sf.write(REFS / f"{p}.wav", x, sr, subtype="PCM_16")
        chosen[p] = embed(x, sr)
        print("  ->", f.stem)
    for a_, b in itertools.combinations(chosen, 2):
        print(f"{a_:14s} {b:14s} alike {alike(chosen[a_], chosen[b]):.2f}")


if __name__ == "__main__":
    main()
