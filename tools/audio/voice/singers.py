#!/usr/bin/env python3
"""Vowels and hums from invented voices, for the choir and for the tune. Resumable.

    singers.py speak [solo]  ask the engine for held sounds (slow)
    singers.py measure       turn them into envelopes: build/audio/singers.npz, build/audio/hum/*.npz
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import numpy as np
import soundfile as sf

from lib.choir import BINS, FREQS
from lib.core import CACHE

OUT = CACHE / "voice" / "singers"
REFS = CACHE / "voice" / "refs"
SOUNDS = {"a": "Aaaaaaah. Aaaaaaaah.", "o": "Ohhhhhhh. Ohhhhhhhh.", "u": "Oooooooh. Ooooooooh.", "m": "Mmmmmmmm. Mmmmmmmmm. Mmmmmmm."}
VOICES = {
    "s0": "A young woman, a choir soprano, pure clear light voice, holding one long steady note",
    "s1": "A woman of forty, warm soprano voice, holding one long steady quiet note",
    "s2": "A girlish light female voice, breathy, holding one long steady note",
    "a0": "A mature woman with a dark warm alto voice, holding one long steady note",
    "a1": "An old woman with a soft low voice, holding one long steady note",
    "t0": "A young man with a clear light tenor voice, holding one long steady note",
    "t1": "A man of forty with a warm tenor voice, holding one long steady quiet note",
    "b0": "A big man with a very deep resonant bass voice, holding one long steady note",
    "b1": "An old man with a deep soft bass voice, holding one long steady note",
}
SOLO = {"naani": "humming softly to herself, content", "wanderer": "humming quietly to himself"}


def speak():
    from voice.engine import Engine

    OUT.mkdir(parents=True, exist_ok=True)
    jobs = []
    for who, how in SOLO.items():
        for k in range(3):
            jobs.append((f"{who}_m{k}", f"({how}){SOUNDS['m']}", (REFS / f"{who}.wav").read_bytes(), 40 + k))
        for v in "au":
            jobs.append((f"{who}_{v}0", f"(holding a long, soft, steady note){SOUNDS[v]}", (REFS / f"{who}.wav").read_bytes(), 50))
    for who, how in () if "solo" in sys.argv else VOICES.items():
        for v, text in SOUNDS.items():
            jobs.append((f"{who}_{v}0", f"({how}){text}", None, 60))
    jobs = [j for j in jobs if not (OUT / f"{j[0]}.wav").exists()]
    if not jobs:
        return
    with Engine("voxcpm2", log=OUT / "server.log") as e:
        for name, text, ref, seed in jobs:
            x, sr = e.say(text, ref, seed, steps=6, n_predict=45)
            sf.write(OUT / f"{name}.wav", x, sr, subtype="PCM_16")
            print(name, round(len(x) / sr, 1), "s", flush=True)


def analyse(f):
    import pyworld as pw
    from scipy.signal import resample_poly

    x, sr = sf.read(f, dtype="float64")
    g = np.gcd(sr, 44100)
    x = resample_poly(x, 44100 // g, sr // g)
    f0, t = pw.harvest(x, 44100, f0_floor=60, f0_ceil=700, frame_period=5.0)
    sp = pw.cheaptrick(x, f0, t, 44100)
    ap = pw.d4c(x, f0, t, 44100)
    return x, f0, sp, ap


def nasal(sp):
    """How closed the mouth is: low energy above 700 Hz against below 400 Hz (dB, higher = more hum)."""
    hz = np.linspace(0, 22050, sp.shape[1])
    lo = sp[:, (hz > 120) & (hz < 420)].mean(axis=1)
    hi = sp[:, (hz > 700) & (hz < 3000)].mean(axis=1)
    return 10 * np.log10(lo / hi)


def steady(f0, sp, want, frames=140, hum=False):
    """The stretch that holds stillest: smallest change of pitch and colour, loud enough, voiced throughout."""
    e = 10 * np.log10(sp.mean(axis=1) + 1e-12)
    v = f0 > 0
    logsp = np.log(sp[:, ::8] + 1e-12)
    logsp -= logsp.mean(axis=1, keepdims=True)
    flux = np.concatenate([[0], np.abs(np.diff(logsp, axis=0)).mean(axis=1)])
    hop = np.concatenate([[0], np.abs(np.diff(np.log2(np.where(v, f0, 1))))])
    cost = flux + 12 * hop + 3.0 * ~v + 0.06 * np.maximum(0, np.percentile(e, 90) - 9 - e)
    if hum:
        cost = cost + 0.08 * np.maximum(0, 16 - nasal(sp))
    for size in (frames, 90, 50, 30):
        if len(f0) > size:
            c = np.convolve(cost, np.ones(size) / size, "valid")
            k = int(np.argmin(c))
            if v[k : k + size].mean() > 0.97:
                return slice(k, k + size), float(c[k])
    return None, 9e9


def measure():
    best, solo = {}, {}
    for f in sorted(OUT.glob("*.wav")):
        who, v = f.stem.rsplit("_", 1)
        x, f0, sp, ap = analyse(f)
        s, cost = steady(f0, sp, v[0], hum=v[0] == "m")
        if s is None:
            print(f"{f.stem:14s} nothing steady")
            continue
        hz = np.linspace(0, 22050, sp.shape[1])
        env = np.sqrt(np.stack([np.interp(FREQS, hz, row) for row in sp[s]]))
        env /= np.sqrt((env**2).sum(axis=1, keepdims=True))
        print(f"{f.stem:14s} {len(env) * 5} ms at {np.median(f0[s]):.0f} Hz, restless {cost:.2f}, closed {np.median(nasal(sp[s])):.0f} dB", flush=True)
        if who in SOLO:
            if v[0] == "m" and cost < solo.get(who, (9e9,))[0]:
                solo[who] = (cost, f0[s], sp[s], ap[s])
        elif cost < 1.6:
            best[f"{who[0]}_{who}_{v[0]}"] = env.astype(np.float32)
    np.savez_compressed(CACHE / "singers.npz", **best)
    (CACHE / "hum").mkdir(parents=True, exist_ok=True)
    for who, (_, f0, sp, ap) in solo.items():
        np.savez_compressed(CACHE / "hum" / f"{who}.npz", f0=f0, sp=sp.astype(np.float32), ap=ap.astype(np.float32))
    print(len(best), "choir envelopes,", len(solo), "solo hums")


if __name__ == "__main__":
    {"speak": speak, "measure": measure}[sys.argv[1]]()
