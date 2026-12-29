#!/usr/bin/env python3
"""The Millions. Two dozen invented people say a few words each; everything else is arithmetic.

    crowd.py speak      ask the engine (slow, resumable)
    crowd.py build      write the crowd lines of the script to assets/audio/voice

"We are still here" has four syllables and the Word has four beats: WE . . ARE still HERE.
They say it as people say good night to a child, together but never machine-perfect.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import numpy as np
import soundfile as sf

from lib import space
from lib.core import CACHE, REPO, SR, add, bandpass, db, fade, highpass, lowpass, n, save_ogg, seeded, stereo
from lib.sampler import read_at

OUT = CACHE / "voice" / "crowd"
PHRASES = ["We are still here", "Still here", "Come home", "Walk with us", "Not far", "Run", "Heavy", "Light", "Wait", "Good night"]
TEXT = "We are still here. Still here. Come home. Walk with us. Not far. Run! Heavy. Light. Wait. Good night."
PEOPLE = [
    "An old woman, warm and hoarse", "A young woman, clear and shy", "A middle-aged man, deep and plain", "A boy of nineteen, light voice",
    "An old man, cracked and gentle", "A big man, bass voice, calm", "A woman of forty, low and steady", "A woman of thirty, bright and warm",
    "A tired man of fifty, gravelly", "A thin old man, papery voice", "A cheerful stout woman", "A quiet man of thirty, tenor",
    "A girl of twenty, soft and breathy", "A stern old woman, firm voice", "A young man, eager and open", "A man of sixty, slow and kind",
    "A woman of fifty, husky", "A nervous young man", "A mother speaking to a sleeping child", "A baritone of forty, resonant",
    "An elderly woman, thin and sweet", "A soldier, plain and steady", "A nurse, calm and kind", "A cook, loud and friendly",
]


def speak():
    from voice.engine import Engine

    OUT.mkdir(parents=True, exist_ok=True)
    todo = [k for k in range(len(PEOPLE)) if not (OUT / f"p{k:02d}.wav").exists()]
    if not todo:
        return
    with Engine("voxcpm2", log=OUT / "server.log") as e:
        for k in todo:
            x, sr = e.say(f"({PEOPLE[k]}, British, speaking slowly and gently){TEXT}", seed=300 + k, steps=5, n_predict=110)
            sf.write(OUT / f"p{k:02d}.wav", x, sr, subtype="PCM_16")
            print(k, PEOPLE[k], round(len(x) / sr, 1), "s", flush=True)


def cut():
    """Find every word of every person."""
    from voice.measure import hear, plain
    from voice.post import bring

    people = []
    for f in sorted(OUT.glob("p*.wav")):
        note = f.with_suffix(".json")
        x, sr = sf.read(f, dtype="float32")
        if not note.exists():
            note.write_text(json.dumps(hear(x, sr, prompt=TEXT)[1]))
        w = [(plain(a), b, c) for a, b, c, p in json.loads(note.read_text())]
        x = bring(x, sr)
        found = {}
        seq = [a for a, _, _ in w]
        for ph in PHRASES:
            target = plain(ph).split()
            hits = [i for i in range(len(seq) - len(target) + 1) if seq[i : i + len(target)] == target]
            if ph == "Still here":  # not the one inside the long phrase
                hits = [i for i in hits if i == 0 or seq[i - 1] != "are"]
            if hits:
                i = hits[0]
                found[ph] = [x[max(0, n(w[j][1] - 0.03)) : n(w[j][2] + 0.05)] for j in range(i, i + len(target))]
        people.append(found)
    return people


def stretch(x, seconds, semis=0.0):
    """Hold a word for as long as the beat lasts, in the same voice (WORLD)."""
    import pyworld as pw

    y = x.astype(np.float64)
    f0, t = pw.dio(y, SR, f0_floor=60, f0_ceil=420, frame_period=5)
    f0 = pw.stonemask(y, f0, t, SR)
    sp, ap = pw.cheaptrick(y, f0, t, SR), pw.d4c(y, f0, t, SR)
    k, m = len(f0), max(8, int(seconds / 0.005))
    if m > k:  # only the vowel is held: consonants keep their speed
        e = sp.sum(axis=1) * (f0 > 0)
        c = int(np.argmax(np.convolve(e, np.ones(5), "same")))
        c = int(np.clip(c, 3, k - 4))
        i = np.concatenate([np.arange(c), c + 2.0 * np.sin(np.linspace(0, 9, m - k)), np.arange(c, k)])[:m]
    else:
        i = np.linspace(0, k - 1, m)
    j = np.clip(np.round(i).astype(int), 0, k - 1)
    return pw.synthesize(np.ascontiguousarray(f0[j] * 2 ** (semis / 12)), np.ascontiguousarray(sp[j]), np.ascontiguousarray(ap[j]), SR, 5).astype(np.float32)


HOLD = {"we": 0.72, "are": 0.36, "still": 0.36, "here": 1.05, "come": 0.7, "home": 1.0, "walk": 0.7, "with": 0.3, "us": 0.8, "not": 0.34, "far": 0.8, "heavy": 0.62, "light": 0.34, "wait": 0.6, "run": 0.85}


def crowd(people, plan, voices, seconds, loose, seed, near=1.0, room="vast", wet=-6, thick=0.0, dull=9000, width=0.95):
    """plan = [(start s, phrase, word number)]. `thick` smears copies over so many seconds: thousands."""
    rng = seeded("crowd", seed)
    out = np.zeros((n(seconds), 2), np.float32)
    usable = [p for p in people if all(ph in p for _, ph, _ in plan)]
    memo = {}
    # a word is held for its own length, but never over the next beat
    gaps = [b[0] - a[0] for a, b in zip(plan, plan[1:])] + [9.0]
    for v in range(voices):
        who = int(rng.integers(len(usable)))
        semis = float(np.clip(rng.normal(0, 1.4), -3, 3)) if v >= len(usable) else 0.0
        p = rng.uniform(-width, width)
        far = rng.random()
        lag = rng.normal(0, loose * 0.7)
        for (at, ph, k), gap in zip(plan, gaps):
            hold = min(HOLD.get(ph.lower().split()[k], 0.5), gap)
            key = (who, round(semis * 2) / 2, ph, k, hold)
            if key not in memo:
                memo[key] = stretch(usable[who][ph][k], hold, key[1])
                memo[key] = memo[key] / (np.sqrt(np.mean(memo[key] ** 2)) + 1e-9) * 0.05
            x = lowpass(memo[key], dull * (1 - 0.6 * far), 1)
            a = (p + 1) * np.pi / 4
            add(out, np.stack([x * np.cos(a), x * np.sin(a)], 1), n(max(0, at + 0.05 + lag + rng.normal(0, loose))), db(-9 * far))
    if thick:
        ir = np.zeros((n(thick), 2), np.float32)
        for _ in range(int(900 * thick / 0.3)):
            i = int(abs(rng.normal(0, 0.42)) * len(ir)) % len(ir)
            ir[i, rng.integers(2)] += rng.normal(0, 1)
        from scipy.signal import oaconvolve

        ir /= np.sqrt((ir**2).sum() / 2)
        out = np.stack([oaconvolve(out[:, c], ir[:, c])[: len(out)] for c in (0, 1)], 1).astype(np.float32) * 0.85 + out * 0.4
    dry = highpass(out, 110)
    return dry * near + space.reverb(dry, room, tail=False) * db(wet)


def build():
    from voice.post import LUFS, tone

    P = cut()
    print(len(P), "people;", {ph: sum(ph in p for p in P) for ph in PHRASES})
    we = [(0.0, "We are still here", 0), (0.9, "We are still here", 1), (1.35, "We are still here", 2), (1.8, "We are still here", 3)]
    still = [(0.0, "Still here", 0), (0.45, "Still here", 1)]
    jobs = {
        "ch7_150": dict(plan=still, voices=9, seconds=5.5, loose=0.16, near=0.9, wet=-7),
        "ch7_160": dict(plan=still, voices=90, seconds=7.0, loose=0.075, thick=0.12, near=0.7, wet=-4),
        "ch7_170": dict(plan=we, voices=150, seconds=11.0, loose=0.05, thick=0.24, near=0.8, wet=-2),
        "ch8_160": dict(plan=[(0.0, "Run", 0)], voices=150, seconds=7.0, loose=0.09, thick=0.3, near=0.9, wet=-3),
        "millions_keep_time_01": dict(plan=[(0.0, "Heavy", 0), (0.45, "Wait", 0), (0.9, "Heavy", 0), (1.35, "Light", 0), (1.8, "Heavy", 0)], voices=90, seconds=7.0, loose=0.05, thick=0.12, wet=-4),
        "millions_keep_time_02": dict(plan=[(0.0, "Walk with us", 0), (0.9, "Walk with us", 1), (1.35, "Walk with us", 2)], voices=80, seconds=6.5, loose=0.05, thick=0.12, wet=-4),
        "millions_keep_time_03": dict(plan=[(0.0, "Come home", 0), (0.9, "Come home", 1)], voices=100, seconds=6.5, loose=0.05, thick=0.16, wet=-4),
        "millions_keep_time_04": dict(plan=[(0.0, "Not far", 0), (0.45, "Not far", 1), (1.8, "Not far", 0), (2.25, "Not far", 1)], voices=80, seconds=7.5, loose=0.05, thick=0.12, wet=-4),
    }
    for id, j in jobs.items():
        x = crowd(P, seed=id, **j)
        x = tone(fade(x, 0, 2.5), LUFS + (1 if id in ("ch7_170", "ch8_160") else 0))
        save_ogg(REPO / "assets" / "audio" / "voice" / f"{id}.ogg", x, 0.45)
        print(id, round(len(x) / SR, 1), "s", flush=True)
    # A bed of the same people, saying nothing in particular: see sfx/people.py.
    np.savez_compressed(OUT / "words.npz", **{f"{i}_{ph.replace(' ', '-')}_{k}": w for i, p in enumerate(P) for ph, ws in p.items() for k, w in enumerate(ws)})


if __name__ == "__main__":
    {"speak": speak, "build": build}[sys.argv[1]]()
