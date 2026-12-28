"""CC0 field recordings (see sources.json and CREDITS.md), cleaned and cut into single events."""

from __future__ import annotations

import json
import os
from functools import lru_cache
from pathlib import Path

import numpy as np
from scipy import signal

from lib.core import SR, db, fade, follow, highpass, load, lowpass, mono, n, to_db

CLIPS = Path(os.environ.get("NOCT_CLIPS", "sources/clips"))
LIST = Path(__file__).with_name("sources.json")


@lru_cache(maxsize=64)
def clip(id: int, clean: float = 1.0) -> np.ndarray:
    """A recording as mono, high-passed, with its steady background gated away, peak -3 dB."""
    x = highpass(mono(load(CLIPS / f"{id}.wav")), 35)
    if clean > 0 and len(x) > 4096:
        x = denoise(x, clean)
    return (x / (np.abs(x).max() + 1e-9) * 0.7).astype(np.float32)


def denoise(x, strength=1.0):
    f, t, s = signal.stft(x, SR, nperseg=1024, noverlap=768)
    m = np.abs(s)
    floor = np.percentile(m, 12, axis=1, keepdims=True) * 2.2 * strength
    g = np.clip(1 - (floor / (m + 1e-9)) ** 1.5, 0.03, 1)
    k = np.ones((3, 5)) / 15
    g = signal.convolve2d(g, k, mode="same", boundary="symm")
    return signal.istft(s * g, SR, nperseg=1024, noverlap=768)[1][: len(x)].astype(np.float32)


@lru_cache(maxsize=64)
def events(id: int, seconds: float = 0.45, clean: float = 1.0, gap: float = 0.18) -> list[np.ndarray]:
    """Cut a recording at its attacks, loudest first, each normalised to the same peak."""
    x = clip(id, clean)
    e = follow(x, 8)
    rise = np.maximum(e[n(0.012) :] - e[: -n(0.012)], 0)
    hits, order = [], np.argsort(rise[:: n(0.004)])[::-1] * n(0.004)
    top = rise.max()
    for i in order:
        if rise[i] < top * 0.18 or len(hits) >= 24:
            break
        if all(abs(i - h) > n(gap) for h in hits):
            hits.append(int(i))
    out = []
    for h in hits:
        a = max(0, h - n(0.006))
        y = x[a : a + n(seconds)]
        if len(y) > n(0.05):
            y = fade(y, 0.002, min(0.12, len(y) / SR / 2))
            out.append(y / (np.abs(y).max() + 1e-9) * 0.7)
    return out


def pick(ids, i, seconds=0.45, clean=1.0) -> np.ndarray:
    """The i-th event out of several recordings, going round all of them."""
    pools = [events(k, seconds, clean) for k in ids]
    pool = pools[i % len(pools)]
    return pool[(i // len(pools)) % len(pool)]


def repitch(x, ratio):
    """Faster and higher, or slower and lower, like tape."""
    from lib.sampler import read_at

    return read_at(np.stack([x, x], 1), np.arange(0, len(x) - 2, ratio))[:, 0]
