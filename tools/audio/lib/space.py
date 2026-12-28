"""Rooms. Impulse responses are synthesised (dense decaying noise plus early reflections), so no
recorded response, and no licence, is involved.

Each room is described by its decay time in a few bands. The late field is frequency-dependent
noise whose density builds up over the first moments, which is what makes a space sound large.
"""

from __future__ import annotations

import math
from functools import lru_cache

import numpy as np
from scipy import signal

from .core import SR, bandpass, db, fit, highpass, lowpass, n, seeded

BANDS = (125, 250, 500, 1000, 2000, 4000, 8000)

# name: decay seconds per band, predelay, build-up time, early reflections (count, spread s, gain dB)
ROOMS = {
    # The brass-lined Tower: small, bright, close.
    "tower": ((0.9, 1.0, 1.1, 1.1, 1.0, 0.8, 0.5), 0.008, 0.01, (14, 0.05, -4)),
    # A sunlit field: nearly nothing but air and one hedge.
    "meadow": ((0.5, 0.6, 0.7, 0.7, 0.6, 0.4, 0.2), 0.012, 0.03, (5, 0.09, -12)),
    # Concert hall, for the humane cues.
    "hall": ((3.2, 3.1, 2.9, 2.6, 2.1, 1.4, 0.8), 0.024, 0.05, (18, 0.09, -7)),
    # The Night Land: enormous, dark, no walls near you.
    "vast": ((11.0, 10.0, 8.0, 5.8, 3.4, 1.7, 0.7), 0.065, 0.22, (6, 0.25, -14)),
    # The Lesser Redoubt: hollow metal and stone, with flutter.
    "hollow": ((5.0, 6.0, 5.5, 4.6, 3.2, 1.9, 1.0), 0.035, 0.07, (16, 0.22, -8)),
    # The great gorge: long rocky slaps.
    "gorge": ((7.0, 7.0, 6.0, 4.6, 3.0, 1.6, 0.7), 0.11, 0.18, (12, 0.7, -9)),
    # The aether: no early field at all, brighter than nature, endless.
    "aether": ((5.0, 6.0, 7.5, 8.0, 7.5, 6.0, 3.6), 0.045, 0.35, (0, 0.0, 0)),
}


@lru_cache(maxsize=16)
def impulse(room: str) -> np.ndarray:
    decays, pre, build, (count, spread, early_db) = ROOMS[room]
    rng = seeded("room", room)
    length = n(max(decays) * 1.05 + pre)
    t = np.arange(length) / SR
    out = np.zeros((length, 2), dtype=np.float32)
    edges = [40] + [math.sqrt(a * b) for a, b in zip(BANDS, BANDS[1:])] + [15000]
    for i, rt in enumerate(decays):
        noise = rng.standard_normal((length, 2)).astype(np.float32)
        band = bandpass(noise, edges[i], edges[i + 1], 2)
        out += band * np.exp(-6.9078 * t / rt).astype(np.float32)[:, None]
    # Mid/side: keep the lows centred so that heavy sounds stay solid.
    mid, side = out.mean(axis=1), (out[:, 0] - out[:, 1]) / 2
    side = highpass(side, 160, 1) * 1.15
    out = np.stack([mid + side, mid - side], axis=1)
    out *= (1 - np.exp(-t / max(build, 1e-3))).astype(np.float32)[:, None]
    out = np.concatenate([np.zeros((n(pre), 2), np.float32), out])[:length]
    out /= math.sqrt(float(np.square(out).sum()) / 2)
    if count:
        early = np.zeros_like(out)
        for k in range(count):
            at = n(pre * 0.4 + spread * ((k + rng.random()) / count) ** 1.3)
            g = db(early_db) * math.exp(-1.6 * k / count) * rng.choice([-1, 1])
            p = rng.uniform(-0.9, 0.9)
            if at < length:
                early[at] += g * np.array([math.cos((p + 1) * math.pi / 4), math.sin((p + 1) * math.pi / 4)])
        early = lowpass(early, 1500 + 6500 * min(1, decays[5] / 1.5), 1)
        out += early
    return out.astype(np.float32)


def reverb(x: np.ndarray, room: str, tail: bool = True) -> np.ndarray:
    """Fully wet signal. With tail=False the result has the length of the input."""
    ir = impulse(room)
    x = np.stack([x, x], 1) if x.ndim == 1 else x
    y = np.stack([signal.oaconvolve(x[:, c], ir[:, c]) for c in (0, 1)], axis=1)
    return fit(y, len(x) + (len(ir) if tail else 0)).astype(np.float32)


def place(x: np.ndarray, room: str, wet_db: float, dry_db: float = 0.0, tail: bool = True):
    wet = reverb(x, room, tail)
    dry = np.stack([x, x], 1) if x.ndim == 1 else x
    wet *= db(wet_db)
    wet[: len(dry)] += dry * db(dry_db)
    return wet


def ir_bed(name: str, seconds: float, lo: float, hi: float) -> np.ndarray:
    """Stereo decorrelated noise in a band: raw material for wind and air."""
    rng = seeded("bed", name)
    return bandpass(rng.standard_normal((n(seconds), 2)).astype(np.float32), lo, hi, 2)
