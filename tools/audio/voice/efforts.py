#!/usr/bin/env python3
"""Naani's gasps, cries and efforts, in her own invented voice. Resumable.

    efforts.py speak | cut
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import numpy as np
import soundfile as sf

from lib.core import CACHE, SR, fade, follow, n, save_wav, to_db

OUT = CACHE / "voice" / "efforts"
REFS = CACHE / "voice" / "refs"
ASK = {
    "gasp": ("a sudden frightened gasp, breathing in sharply", ["Hah!", "Oh!", "Hhh!", "Ah!"]),
    "struggle": ("straining and struggling, grunting with effort", ["Nngh!", "Hnn!", "Ugh!", "Nnh!"]),
    "cry": ("crying out in alarm", ["Ah!", "No!", "Aah!", "Oh!"]),
    "throw": ("a short grunt of effort, throwing something", ["Hah!", "Hup!", "Hnh!", "Ha!"]),
}


def speak():
    from voice.engine import Engine

    OUT.mkdir(parents=True, exist_ok=True)
    ref = (REFS / "naani.wav").read_bytes()
    todo = [(k, i, how, t) for k, (how, ts) in ASK.items() for i, t in enumerate(ts) if not (OUT / f"raw_{k}_{i}.wav").exists()]
    if todo:
        with Engine("voxcpm2", log=OUT / "server.log") as e:
            for k, i, how, t in todo:
                x, sr = e.say(f"({how}){t}", ref, 70 + i, steps=6, n_predict=14)
                sf.write(OUT / f"raw_{k}_{i}.wav", x, sr, subtype="PCM_16")
                print(k, i, round(len(x) / sr, 1), "s", flush=True)


def cut():
    from voice.post import bring, polish

    for f in sorted(OUT.glob("raw_*.wav")):
        _, k, i = f.stem.split("_")
        x, sr = sf.read(f, dtype="float32")
        x = bring(x, sr)
        e = to_db(follow(x, 15))
        live = np.nonzero(e > e.max() - 26)[0]
        a = live[0]
        gap = np.nonzero(np.diff(live) > n(0.14))[0]  # only the first sound, if there are several
        b = live[gap[0]] if len(gap) else live[-1]
        y = fade(polish(x[max(0, a - n(0.02)) : b + n(0.08)], True), 0.008, 0.07)
        if 0.08 < len(y) / SR < 1.4:
            save_wav(OUT / f"naani_{k}_{i}.wav", y / np.abs(y).max() * 0.6)
            print(k, i, round(len(y) / SR, 2), "s")


if __name__ == "__main__":
    {"speak": speak, "cut": cut}[sys.argv[1]]()
