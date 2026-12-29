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
from lib.core import CACHE, REPO, SR, add, db, fade, follow, highpass, lowpass, n, save_ogg, seeded, to_db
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


def sounding(x):
    """The stretches of speech between the pauses, in seconds."""
    e = to_db(follow(x, 12))
    live = np.nonzero(e > np.percentile(e, 95) - 32)[0]
    ends = np.nonzero(np.diff(live) > n(0.11))[0]
    return [(a / SR, b / SR) for a, b in zip(live[np.r_[0, ends + 1]], live[np.r_[ends, len(live) - 1]]) if b - a > n(0.06)]


def edges(runs, a, b):
    """The transcript is late after a pause: a phrase begins and ends where its sound does."""
    near = [r for r in runs if r[0] < b - 0.02 and r[1] > a + 0.02] or [min(runs, key=lambda r: abs(r[0] - a))]
    return near[0][0], near[-1][1]


def cut():
    """Every phrase of every person, and where its words begin."""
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
        runs = sounding(x)
        found = {}
        seq = [a for a, _, _ in w]
        for ph in PHRASES:
            target = plain(ph).split()
            hits = [i for i in range(len(seq) - len(target) + 1) if seq[i : i + len(target)] == target]
            if ph == "Still here":  # not the one inside the long phrase
                hits = [i for i in hits if i == 0 or seq[i - 1] != "are"]
            if hits:
                i, k = hits[0], hits[0] + len(target)
                a, b = edges(runs, w[i][1], w[k - 1][2])
                inner = [w[j][1] for j in range(i + 1, k)]
                cuts = [a, *inner, b]
                long = [d - c for c, d in zip(cuts, cuts[1:])]
                # whoever ran two phrases together is left out of this one
                if min(long) > 0.07 and max([0, *long[:-1]]) < 0.65 and long[-1] < 1.1:
                    a = max(0, a - 0.03)
                    found[ph] = (x[n(a) : n(b + 0.05)], [c - a for c in cuts[:-1]])
        people.append(found)
    return people


def taps(x, words):
    """Where a listener would tap: the rise into each vowel, not the hiss before it."""
    e = to_db(follow(lowpass(highpass(x, 200), 2500), 10))
    out = []
    for a, b in zip(words, [*words[1:], len(x) / SR]):
        w = e[n(a) : n(b)]
        out.append(a + int(np.argmax(w > w.max() - 5)) / SR)
    return out


def chant(x, at, beats, last, semis=0.0):
    """The same person saying the same phrase, with its vowels on the beats (WORLD).

    Only vowels are held; the consonants between them keep their speed, so the words survive.
    """
    import pyworld as pw

    y = x.astype(np.float64)
    f0, t = pw.dio(y, SR, f0_floor=60, f0_ceil=420, frame_period=5)
    f0 = pw.stonemask(y, f0, t, SR)
    sp, ap = pw.cheaptrick(y, f0, t, SR), pw.d4c(y, f0, t, SR)
    loud = sp.sum(axis=1) * (f0 > 0)
    T = [int(a / 0.005) for a in at] + [len(f0)]
    D = [int((b - a) / 0.005) for a, b in zip(beats, beats[1:])] + [int(last / 0.005)]
    i = [np.arange(T[0], dtype=float)]
    for a, b, d in zip(T, T[1:], D):
        if d <= b - a:
            i.append(np.linspace(a, b, d, endpoint=False))
            continue
        c = a + int(np.argmax(loud[a : max(a + 1, min(b, a + 24))]))
        more = d - (b - a)
        i += [np.arange(a, c), c + 1.5 * np.sin(np.linspace(0, 0.05 * more, more)), np.arange(c, b)]
    j = np.clip(np.round(np.concatenate(i)).astype(int), 0, len(f0) - 1)
    return pw.synthesize(np.ascontiguousarray(f0[j] * 2 ** (semis / 12)), np.ascontiguousarray(sp[j]), np.ascontiguousarray(ap[j]), SR, 5).astype(np.float32)


LEAD = 0.25  # the hiss of "still" comes before its beat
HOLD = {"here": 0.75, "home": 0.7, "us": 0.5, "far": 0.6, "run": 0.6}  # how long a last word rings
MEMO = {}


def crowd(people, plan, voices, seconds, loose, seed, core=16, front=0.0, ragged=0.0, room="vast", wet=-9, thick=0.0, dull=9000, width=0.95):
    """plan = [(phrase, the beats of its words in seconds)].

    `core` people stand near enough to be understood, at `front` dB over the rest; `thick`
    smears the rest over so many seconds: thousands. `ragged`: one begins, the others answer
    within so many seconds.
    """
    rng = seeded("crowd", seed)
    near, mass = np.zeros((n(seconds), 2), np.float32), np.zeros((n(seconds), 2), np.float32)
    usable = [i for i, p in enumerate(people) if all(ph in p for ph, _ in plan)]
    # the last word of a phrase rings, but there is air before the next phrase
    room_for = [b[1][0] - a[1][-1] - 0.05 for a, b in zip(plan, plan[1:])] + [9.0]
    for v in range(voices):
        close = v < core
        who = usable[v % len(usable)] if close else usable[int(rng.integers(len(usable)))]
        semis = 0.0 if close else float(np.clip(rng.normal(0, 1.4), -3, 3))
        p = rng.uniform(-width, width) * (0.6 if close else 1)
        far = 0.0 if close else rng.random()
        apart = loose * (0.5 if close else 1)
        lag = rng.uniform(0.6, ragged) if ragged and v else rng.normal(0, apart)
        for (ph, beats), space_left in zip(plan, room_for):
            key = (who, round(semis * 2) / 2, ph, tuple(np.round(np.diff(beats), 2)), round(space_left, 2))
            if key not in MEMO:
                x, words = people[who][ph]
                at = taps(x, words)
                last = min(max(len(x) / SR - at[-1], HOLD.get(ph.lower().split()[-1], 0)), space_left)
                y = fade(chant(x, at, beats, last, key[1]), 0.004, 0.05)
                MEMO[key] = (y / (np.sqrt(np.mean(y**2)) + 1e-9) * 0.05, at[0])
            x, tap = MEMO[key]
            x = lowpass(x, dull * (1 - 0.6 * far), 1)
            a = (p + 1) * np.pi / 4
            start = n(LEAD + beats[0] - tap + lag + rng.normal(0, apart * 0.5))
            add(near if close else mass, np.stack([x * np.cos(a), x * np.sin(a)], 1), max(0, start), db(-9 * far))
    if thick:
        ir = np.zeros((n(thick), 2), np.float32)
        for _ in range(int(900 * thick / 0.3)):
            i = int(abs(rng.normal(0, 0.42)) * len(ir)) % len(ir)
            ir[i, rng.integers(2)] += rng.normal(0, 1)
        from scipy.signal import oaconvolve

        ir /= np.sqrt((ir**2).sum() / 2)
        mass = np.stack([oaconvolve(mass[:, c], ir[:, c])[: len(mass)] for c in (0, 1)], 1).astype(np.float32)
    level = lambda x: np.sqrt(np.mean(x**2)) + 1e-9
    if voices > core:
        mass *= level(near) / level(mass) * db(-front)
    dry = highpass(near + mass, 160)
    return dry + space.reverb(dry, room, tail=False) * db(wet)


def lines():
    """The crowd lines of the script, on the beats of the Word."""
    we = [("We are still here", [0, 0.9, 1.35, 1.8])]
    still = [("Still here", [0, 0.45])]
    beat = [("Heavy", [0]), ("Wait", [0.45]), ("Heavy", [0.9]), ("Light", [1.35]), ("Heavy", [1.8])]
    walk = [("Walk with us", [0, 0.26, 0.4])]  # as people say it: slower, nobody can make it out
    home = [("Come home", [0, 0.9])]
    far = [("Not far", [0, 0.45]), ("Not far", [1.8, 2.25])]
    return {
        "ch7_150": dict(plan=still, voices=9, core=9, seconds=5.5, loose=0.1, ragged=2.0, wet=-15),
        "ch7_160": dict(plan=still, voices=90, core=3, seconds=6.0, loose=0.025, thick=0.09, front=4, wet=-13),
        "ch7_170": dict(plan=we, voices=170, core=22, seconds=9.0, loose=0.02, thick=0.14, front=7, wet=-12),
        "ch8_160": dict(plan=[("Run", [0])], voices=150, seconds=6.0, loose=0.035, thick=0.16, front=5, wet=-11),
        "millions_keep_time_01": dict(plan=beat, voices=90, seconds=6.0, loose=0.02, thick=0.08, front=6, wet=-14),
        "millions_keep_time_02": dict(plan=walk, voices=80, seconds=6.0, loose=0.02, thick=0.08, front=8, wet=-14),
        "millions_keep_time_03": dict(plan=home, voices=100, core=1, seconds=6.0, loose=0.02, thick=0.09, front=2, wet=-14),
        "millions_keep_time_04": dict(plan=far, voices=80, seconds=6.5, loose=0.02, thick=0.08, front=6, wet=-14),
    }


def build():
    from voice.post import LUFS, tone

    P = cut()
    print(len(P), "people;", {ph: sum(ph in p for p in P) for ph in PHRASES})
    for id, j in lines().items():
        x = crowd(P, seed=id, **j)
        x = tone(fade(x, 0, 2.5), LUFS + (1 if id in ("ch7_170", "ch8_160") else 0))
        save_ogg(REPO / "assets" / "audio" / "voice" / f"{id}.ogg", x, 0.45)
        print(id, round(len(x) / SR, 1), "s", flush=True)
    # A bed of the same people, saying nothing in particular: see sfx/people.py.
    words = {}
    for i, p in enumerate(P):
        for ph, (x, at) in p.items():
            for k, (a, b) in enumerate(zip(at, [*at[1:], len(x) / SR])):
                words[f"{i}_{ph.replace(' ', '-')}_{k}"] = fade(x[max(0, n(a - 0.02)) : n(b + 0.03)], 0.004, 0.01)
    np.savez_compressed(OUT / "words.npz", **words)


if __name__ == "__main__":
    {"speak": speak, "build": build}[sys.argv[1]]()
