"""Synthesised layers: drones, bowed metal, stretched textures, grains."""

from __future__ import annotations

import math

import numpy as np
from numba import njit

from .core import SR, add, bandpass, db, fade, highpass, lowpass, n, reson, seeded, stereo, to_db


def wander(length: int, rate: float, rng, lo=-1.0, hi=1.0) -> np.ndarray:
    """Smooth random motion: cubic-ish interpolation between random points, `rate` points a second."""
    k = int(length / SR * rate) + 4
    pts = rng.uniform(lo, hi, k)
    x = np.arange(length) / SR * rate
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    return (pts[i] * (1 - f) + pts[i + 1] * f).astype(np.float32)


def drone(hz: float, seconds: float, seed=0, partials=((1, 0), (2, -14), (3, -24)), spread=0.25, move=0.12):
    """Beating low tone. Each partial is a small cluster of slightly mistuned sines."""
    rng = seeded("drone", hz, seed)
    m = n(seconds)
    t = np.arange(m) / SR
    out = np.zeros((m, 2), np.float32)
    for mult, g in partials:
        for _ in range(4):
            f = hz * mult + rng.uniform(-spread, spread) * mult**0.5
            ph = rng.uniform(0, 2 * math.pi)
            a = 0.5 + 0.5 * wander(m, move, rng, 0, 1)
            s = np.sin(2 * math.pi * f * t + ph).astype(np.float32) * a * db(g) * 0.25
            # Below 120 Hz stay centred; upper partials may drift to the sides.
            p = 0.0 if f < 120 else rng.uniform(-0.8, 0.8)
            c = (p + 1) * math.pi / 4
            out[:, 0] += s * math.cos(c) * 1.414
            out[:, 1] += s * math.sin(c) * 1.414
    return out


def stretch(x: np.ndarray, factor: float, seconds: float | None = None, window=0.35, seed=0, tilt=0.0):
    """Extreme time-stretch by phase-randomised overlapping spectra: turns a struck gong into weather."""
    x = stereo(x)
    w = int(window * SR) // 2 * 2
    hop = w // 2
    rng = seeded("stretch", seed, len(x))
    win = (1 - np.linspace(-1, 1, w) ** 2) ** 1.25
    win = win.astype(np.float32)
    total = n(seconds) if seconds else int(len(x) * factor)
    out = np.zeros((total + 2 * w, 2), np.float32)
    x = np.pad(x, [(0, w), (0, 0)])
    pos, at = 0.0, 0
    step = hop / factor
    shape = np.fft.rfftfreq(w, 1 / SR)
    shape = np.maximum(shape, 20) ** tilt
    shape /= shape[len(shape) // 40]
    while at < total:
        i = int(pos) % max(1, len(x) - w)
        spec = np.abs(np.fft.rfft(x[i : i + w] * win[:, None], axis=0)) * shape[:, None]
        ph = rng.uniform(0, 2 * math.pi, spec.shape[0])
        width = rng.normal(0, 0.6, spec.shape[0])
        spec = spec * np.exp(1j * np.stack([ph - width, ph + width], 1))
        out[at : at + w] += np.fft.irfft(spec, w, axis=0).astype(np.float32) * win[:, None]
        pos += step
        at += hop
    return out[hop : hop + total]


def bowed_metal(hz: float, seconds: float, seed=0, ratios=(1, 2.76, 5.40, 8.93, 11.34), bright=0.5):
    """A bar or plate bowed very slowly: narrow modes fed by rough friction noise."""
    rng = seeded("bowed", hz, seed)
    m = n(seconds)
    grit = rng.standard_normal(m).astype(np.float32) * (0.35 + 0.65 * wander(m, 1.4, rng, 0, 1) ** 2)
    out = np.zeros((m, 2), np.float32)
    for i, r in enumerate(ratios):
        f = hz * r * 2 ** (rng.normal(0, 4) / 1200)
        if f > 12000:
            break
        a = db(-9 * i * (1.35 - bright)) * (0.25 + 0.75 * wander(m, 0.35, rng, 0, 1))
        for side in (0, 1):
            s = reson(grit * (1 if side == 0 else -1) if i % 2 else grit, f * (1 + side * 0.0007), 1.1 + 0.5 * i)
            out[:, side] += s * a
    return out / (np.abs(out).max() + 1e-9)


def grains(src: np.ndarray, seconds: float, density: float, size=(0.08, 0.35), pitch=(0,), seed=0, env=None):
    """A cloud of small pieces of a recording, scattered in time, pitch and space."""
    from .sampler import read_at

    src = stereo(src)
    rng = seeded("grains", seed, seconds)
    m = n(seconds)
    out = np.zeros((m + SR, 2), np.float32)
    count = int(seconds * density)
    for _ in range(count):
        at = rng.integers(0, m)
        if env is not None and rng.random() > env[min(at, len(env) - 1)]:
            continue
        k = n(rng.uniform(*size))
        rate = 2 ** ((rng.choice(pitch) + rng.normal(0, 0.05)) / 12)
        a = rng.uniform(0, max(1, len(src) - k * rate - 2))
        g = read_at(src, a + np.arange(k) * rate) * np.hanning(k).astype(np.float32)[:, None]
        p = (rng.uniform(-1, 1) + 1) * math.pi / 4
        g *= np.array([math.cos(p), math.sin(p)], np.float32) * rng.uniform(0.3, 1.0)
        add(out, g, at)
    return out[:m]


@njit(fastmath=True, cache=False)
def _modes(freqs, amps, decs, phases, length, sr, out):
    for i in range(len(freqs)):
        w = 2 * math.pi * freqs[i] / sr
        c, s = 2 * math.cos(w), 0.0
        d = math.exp(-6.9078 / (decs[i] * sr))
        y1 = amps[i] * math.sin(phases[i] - w) / d
        y2 = amps[i] * math.sin(phases[i] - 2 * w) / (d * d)
        for t in range(length):
            s = c * d * y1 - d * d * y2
            out[t] += s
            y2 = y1
            y1 = s


def modal(freqs, amps, decays, seconds, phase0=True, seed=0) -> np.ndarray:
    """Sum of decaying partials: struck metal, stone, wood, skin."""
    out = np.zeros(n(seconds), np.float64)
    freqs = np.asarray(freqs, float)
    keep = freqs < SR * 0.45
    ph = np.zeros(len(freqs)) if phase0 else seeded("modal", seed).uniform(0, 6.283, len(freqs))
    _modes(freqs[keep], np.asarray(amps, float)[keep], np.asarray(decays, float)[keep], ph[keep], len(out), SR, out)
    return out.astype(np.float32)


def noise(seconds: float, seed=0, color=0.0, ch=1) -> np.ndarray:
    """Noise with a spectral slope: 0 white, -1 pink, -2 brown (power)."""
    m = n(seconds)
    rng = seeded("noise", seed, seconds)
    x = rng.standard_normal((m, ch))
    if color:
        s = np.fft.rfft(x, axis=0)
        f = np.maximum(np.fft.rfftfreq(m, 1 / SR), 15)
        s *= (f ** (color / 2))[:, None]
        x = np.fft.irfft(s, m, axis=0)
    x = (x / x.std() * 0.2).astype(np.float32)
    return x[:, 0] if ch == 1 else x


def sweep_filter(x: np.ndarray, hz: np.ndarray, q=2.0, kind="band") -> np.ndarray:
    """State-variable filter whose cutoff follows a curve (wind, whooshes, doors)."""
    y = stereo(x).astype(np.float64)
    out = np.empty_like(y)
    _svf(y, np.clip(hz, 15, SR * 0.24).astype(np.float64), 1.0 / q, {"low": 0, "band": 1, "high": 2}[kind], SR, out)
    return (out if x.ndim == 2 else out[:, 0]).astype(np.float32)


@njit(fastmath=False, cache=False)
def _svf(x, hz, k, kind, sr, out):
    for c in range(x.shape[1]):
        a = b = 0.0
        for i in range(len(x)):
            g = math.tan(math.pi * hz[min(i, len(hz) - 1)] / sr)
            h = 1.0 / (1.0 + g * (g + k))
            v3 = x[i, c] - b
            v1 = h * (a + g * v3)
            v2 = b + g * v1
            a, b = 2 * v1 - a, 2 * v2 - b
            out[i, c] = v2 if kind == 0 else (v1 * k if kind == 1 else x[i, c] - k * v1 - v2)


def seamless(x: np.ndarray, cross: float) -> np.ndarray:
    """Turn a texture into a perfect loop by folding its last seconds over its first (equal power)."""
    k = n(cross)
    body = x[:-k].copy()
    w = np.linspace(0, math.pi / 2, k).astype(np.float32)
    s, c = np.sin(w), np.cos(w)
    if x.ndim == 2:
        s, c = s[:, None], c[:, None]
    body[:k] = body[:k] * s + x[-k:] * c
    return body
