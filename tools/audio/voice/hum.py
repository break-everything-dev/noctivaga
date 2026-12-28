#!/usr/bin/env python3
"""The tune, hummed. The throat is that of our invented speaker (a steady hum of hers, taken apart by
the WORLD vocoder); the melody, the breaths and the small mistakes are written here.

    hum.py            writes build/audio/hum/<who>_<take>.wav, used by the score and the effects
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import numpy as np

from lib.core import CACHE, SR, add, bandpass, follow, highpass, n, peak, save_wav, seeded, shelf
from lib.score import BEAT, parse

STEP = 0.005


def contour(notes, length, rng, human=1.0, vibrato=0.16, stop=False):
    """Pitch (MIDI) and strength per 5 ms frame. notes = [(start s, seconds, midi)]."""
    k = int(length / STEP)
    t = np.arange(k) * STEP
    pitch, amp = np.zeros(k), np.zeros(k)
    pitch[:] = notes[0][2]
    prev = None
    for i, (s, d, p) in enumerate(notes):
        s = s + human * rng.normal(0, 0.012)
        joined = prev is not None and s - prev < 0.09
        p_ = p + human * rng.normal(0, 0.05)
        glide = 0.085 if abs(p - pitch[max(0, int(s / STEP) - 1)]) < 3.5 else 0.12
        w = 1 / (1 + np.exp(np.clip(-(t - s) / (glide / 4), -60, 60))) if joined else (t >= s - 0.02).astype(float)
        base = p_ - (0 if joined else 0.7 * human * np.exp(-np.maximum(t - s, 0) / 0.06))
        # A long note sags a little and is put right: nobody hums like a string.
        base = base - human * 0.10 * np.clip((t - s) / max(d, 0.4), 0, 1) * (d > 1.2)
        pitch = pitch * (1 - w) + base * w
        last = i == len(notes) - 1
        nxt = not last and notes[i + 1][0] - (s + d) < 0.09
        up = np.clip((t - s) / (0.10 if joined else 0.13), 0, 1) ** 0.8
        off = 0.03 if last and stop else 0.10 if nxt else 0.16
        dn = np.clip((s + d - t) / off, 0, 1)
        swell = 0.80 + 0.20 * np.sin(np.pi * np.clip((t - s) / max(d, 0.1), 0, 1)) + 0.02 * (p - 60) * human
        floor = 0.66 if human else 0.93  # she gives each note a tiny push from the chest
        a = swell * (np.maximum(up, floor * joined) * np.maximum(dn, floor * nxt)) * ((t >= s - 0.02) & (t < s + d + 0.02))
        amp = np.maximum(amp, a)
        prev = s + d
    since = np.zeros(k)
    for s, d, _ in notes:
        on = t >= s
        since[on] = np.clip((t[on] - s - 0.45) / 0.8, 0, 1)
    rate = 4.9 if human else 5.2
    ph = 2 * np.pi * np.cumsum(rate * (1 + 0.05 * human * np.interp(t, np.arange(0, length + 1, 0.5), rng.normal(0, 1, len(np.arange(0, length + 1, 0.5)))))) * STEP
    slow = np.interp(t, np.arange(0, length + 1, 0.45), rng.normal(0, 0.055 * human, len(np.arange(0, length + 1, 0.45))))
    return pitch + vibrato * since * np.sin(ph) + slow, amp


def voice_of(who):
    f = CACHE / "hum" / f"{who}.npz"
    if not f.exists():
        raise SystemExit(f"{f.name} is missing: run singers.py first")
    d = np.load(f)
    return d["f0"].astype(float), d["sp"].astype(float), d["ap"].astype(float)


def hum(text, who="naani", take=1, human=1.0, breath=1.0, stop=False, transpose=0, vibrato=0.16, tail=0.6):
    import pyworld as pw

    f0s, sp, ap = voice_of(who)
    rng = seeded("hum", who, take, text)
    notes, beats = parse(text)
    ns = [(at * BEAT + 0.10 * 0, b * BEAT * 0.985, ps[0] + transpose) for at, b, ps, _, _ in notes]
    # She breathes where a phrase ends on a long note, and the note pays for it.
    breaths = []
    if breath > 0:
        out, run = [], 0.0
        for i, (s, d, p) in enumerate(ns):
            run += d
            if run > 6.0 and d >= 1.7 and i + 1 < len(ns) and ns[i + 1][0] - s - d < 0.1:
                d -= 0.42
                breaths.append(s + d + 0.05)
                run = 0.0
            out.append((s, d, p))
        ns = out
    length = beats * BEAT + tail
    pitch, amp = contour(ns, length, rng, human, vibrato, stop)
    k = len(pitch)
    # Wander to and fro through the recorded hum, so that the colour keeps living.
    m = len(f0s)
    walk = np.cumsum(rng.normal(0, 0.9, k)) + rng.integers(0, m)
    idx = np.abs((walk % (2 * m - 2)) - (m - 1)).astype(int) if human else np.full(k, int(np.argsort(sp.sum(axis=1))[m // 2]))
    live = np.clip(np.log2(np.maximum(f0s, 40) / np.median(f0s[f0s > 0])) * 12, -0.5, 0.5)
    f0 = 440 * 2 ** ((pitch + human * 0.5 * live[idx] - 69) / 12)
    f0[amp < 0.004] = 0
    s = sp[idx]
    if human:  # smooth over the joins of the walk
        ker = np.hanning(9)[1:-1]
        ker /= ker.sum()
        s = np.exp(np.apply_along_axis(lambda c: np.convolve(np.pad(c, 3, mode="edge"), ker, "valid"), 0, np.log(s + 1e-16)))
    a = np.clip(ap[idx] * (0.75 if human else 0.35), 1e-6, 1)
    s = s / s.sum(axis=1, keepdims=True) * np.median(sp.sum(axis=1)) * (amp**2)[:, None] + 1e-16
    x = pw.synthesize(f0.astype(np.float64), np.ascontiguousarray(s), np.ascontiguousarray(a), SR, STEP * 1000).astype(np.float32)
    x = highpass(x, 110 if transpose > -6 else 70)
    # The throat was recorded on one note; on others its resonance would make her fade in and out.
    want = np.interp(np.arange(len(x)) / SR, np.arange(k) * STEP, amp)
    have = follow(x, 90)
    ref = np.median(have[want > 0.5]) / np.median(want[want > 0.5])
    g = np.clip(want * ref / (have + 0.02 * ref), 0.2, 6.0)
    ker = np.hanning(n(0.06))
    x = x * np.convolve(g, ker / ker.sum(), "same").astype(np.float32)
    x = x / (np.percentile(np.abs(x), 99.8) + 1e-9) * 0.42
    for at in breaths:
        b = rng.standard_normal(n(0.34)).astype(np.float32)
        b = (bandpass(b, 700, 1500, 1) + 0.7 * bandpass(b, 2200, 4200, 1)) * np.sin(np.linspace(0, np.pi, n(0.34))).astype(np.float32) ** 1.3
        add(x, b, n(at), 0.035 * breath)
    # Lips closed: what escapes is mostly nose.
    return shelf(peak(x, 260, 1.5, 0.8), 3800, -2.0)


def main():
    from score import theme as T

    half = T.bars(T.HALF)
    whole = f"{T.bars(T.HALF, 1, 2, 3)} {T.bars(T.TRUE)}"
    jobs = {
        "mirdath_1": dict(text=half, take=1, stop=True),
        "mirdath_2": dict(text=half, take=2, stop=True),
        "naani_1": dict(text=half, take=3, stop=True, vibrato=0.10),
        "naani_2": dict(text=half, take=4, stop=True, vibrato=0.10),
        "whole_1": dict(text=whole, take=5),
        "last_1": dict(text=f"{T.HALF[2]} {T.bars(T.TRUE)}", take=6, vibrato=0.12),
        "his_1": dict(text=f"{T.HALF[2]} {T.bars(T.TRUE)}", who="wanderer", take=7, transpose=-12, vibrato=0.08),
        "false_1": dict(text=T.bars(T.HALF, 1, 2, 3) + " G4:4 " + T.bars(T.FALSE), take=8, human=0.0, breath=0.0, vibrato=0.10),
        "falsethird_1": dict(text="r:2 B4:2 B4:1 A4:.5 G#4:.5 E4:2 F#4:1 E4:.5 D4:.5 C#4:2", take=9, human=0.0, breath=0.0, vibrato=0.10),
        "falsesixth_1": dict(text="r:2 D4:2 D4:1 C#4:.5 B3:.5 A3:2 F#3:1 A3:.5 G#3:.5 E3:2", take=10, human=0.0, breath=0.0, vibrato=0.10),
    }
    for name, j in jobs.items():
        x = hum(**j)
        save_wav(CACHE / "hum" / f"{name}.wav", x)
        print(name, round(len(x) / SR, 1), "s")


if __name__ == "__main__":
    main()
