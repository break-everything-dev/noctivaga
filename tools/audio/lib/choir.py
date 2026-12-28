"""A wordless choir that belongs to nobody.

Every singer is additive: harmonics of a wandering, vibrating pitch, weighted by a spectral
envelope. The envelopes come from a formant table (vowels as numbers), or, when
`build/audio/singers.npz` exists, from the vowels of our own invented speaking voices (see
voice/singers.py), which sound a good deal more human. No recording of a real singer is used.
"""

from __future__ import annotations

import math
from functools import lru_cache

import numpy as np
from numba import njit

from .core import CACHE, SR, add, db, lowpass, n, seeded, shelf

BINS = 256
TOP = 11025.0
FREQS = np.linspace(0, TOP, BINS)

# (centre Hz, level dB, bandwidth Hz)
FORMANTS = {
    "s": {
        "a": ((800, 0, 90), (1150, -6, 100), (2900, -26, 130), (3900, -24, 150), (4950, -44, 160)),
        "o": ((450, 0, 80), (800, -10, 90), (2830, -24, 120), (3800, -26, 150), (4950, -48, 160)),
        "u": ((325, 0, 70), (700, -15, 80), (2700, -33, 170), (3800, -38, 180), (4950, -56, 200)),
    },
    "a": {
        "a": ((760, 0, 90), (1150, -4, 100), (2800, -20, 130), (3500, -30, 140), (4950, -50, 160)),
        "o": ((450, 0, 80), (800, -9, 90), (2830, -18, 120), (3500, -28, 140), (4950, -52, 160)),
        "u": ((325, 0, 70), (700, -12, 80), (2530, -30, 170), (3500, -38, 180), (4950, -58, 200)),
    },
    "t": {
        "a": ((650, 0, 90), (1080, -6, 100), (2650, -11, 130), (2900, -12, 140), (3250, -24, 150)),
        "o": ((400, 0, 80), (800, -10, 90), (2600, -15, 110), (2800, -15, 140), (3000, -27, 145)),
        "u": ((350, 0, 60), (600, -16, 70), (2700, -20, 110), (2900, -19, 130), (3300, -29, 130)),
    },
    "b": {
        "a": ((600, 0, 70), (1040, -7, 80), (2250, -11, 120), (2450, -12, 130), (2750, -22, 140)),
        "o": ((400, 0, 60), (750, -11, 90), (2400, -20, 110), (2600, -20, 130), (2900, -36, 130)),
        "u": ((350, 0, 60), (600, -16, 90), (2400, -29, 110), (2675, -28, 130), (2950, -36, 130)),
    },
}
RANGES = {"s": (60, 81), "a": (53, 74), "t": (48, 69), "b": (40, 62)}


def _table_envelope(part: str, vowel: str, scale: float) -> np.ndarray:
    if vowel == "m":
        # Lips closed: one low nasal resonance, a hole above it, a little ring on top.
        e = 1 / np.sqrt(1 + ((FREQS - 270 * scale) / 110) ** 2)
        e += 0.05 / np.sqrt(1 + ((FREQS - 1050 * scale) / 130) ** 2)
        e += 0.035 / np.sqrt(1 + ((FREQS - 2250 * scale) / 170) ** 2)
        e += 0.012 / np.sqrt(1 + ((FREQS - 3100 * scale) / 200) ** 2)
        return e * (1 - 0.8 * np.exp(-(((FREQS - 720 * scale) / 160) ** 2)))
    e = np.zeros(BINS)
    for f, g, bw in FORMANTS[part][vowel]:
        e += db(g) / np.sqrt(1 + ((FREQS - f * scale) / (bw * 0.9)) ** 2)
    return e


@lru_cache(maxsize=1)
def _measured():
    p = CACHE / "singers.npz"
    if not p.exists():
        return {}
    d = np.load(p)
    out = {}
    for k in d.files:
        part, who, vowel = k.split("_")
        out.setdefault(part, {}).setdefault(who, {})[vowel] = d[k]
    return out


def _loose(frames: int, every: float, sigma: float, rng) -> np.ndarray:
    """Slow random motion: normal values every so many frames, joined by lines."""
    k = int(frames / every) + 2
    return np.interp(np.arange(frames), np.arange(k) * every, rng.normal(0, sigma, k))


def envelope(part: str, vowel: str, who: int, scale: float, frames: int, rng) -> np.ndarray:
    """(frames, BINS) amplitude envelope that keeps moving the way a held vowel does."""
    known = _measured().get(part)
    if known:
        names = sorted(known)
        d = known[names[who % len(names)]]
        if vowel in d:
            src = d[vowel]
            # Walk to and fro through the measured frames: never still, never repeating.
            walk = np.cumsum(rng.normal(0, 0.55, frames)) + rng.integers(0, len(src))
            walk = np.abs((walk % (2 * len(src) - 2)) - (len(src) - 1))
            i = np.clip(walk.astype(int), 0, len(src) - 1)
            e = src[i]
            if abs(scale - 1) > 0.004:
                g = np.clip(FREQS / scale, 0, TOP)
                e = np.stack([np.interp(g, FREQS, row) for row in e])
            k = np.hanning(9)[1:-1]
            k /= k.sum()
            return np.apply_along_axis(lambda c: np.convolve(np.pad(c, 3, mode="edge"), k, "valid"), 0, e)
    e = _table_envelope(part, vowel, scale)
    wob = _loose(frames, 20, 0.012, rng)
    return np.stack([np.interp(FREQS * (1 + w), FREQS, e) for w in wob])


@njit(fastmath=True, cache=False)
def _sing(f0, env, amp, hop, top, phases, tilt, out):
    """Harmonics with amplitudes read from env at their own frequency; control rate = hop."""
    frames, bins = env.shape
    m = len(out)
    ph = 0.0
    for i in range(m):
        x = i / hop
        k = min(int(x), frames - 2)
        fr = min(x - k, 1.0)
        f = f0[k] * (1 - fr) + f0[k + 1] * fr
        a = amp[k] * (1 - fr) + amp[k + 1] * fr
        ph += 2 * math.pi * f / 44100.0
        if ph > 6.283185307179586:
            ph -= 6.283185307179586
        if a < 1e-5:
            continue
        # Chebyshev recurrence: sin(h*ph) without calling sin for every harmonic.
        c2 = 2 * math.cos(ph)
        s0, s1 = 0.0, math.sin(ph)
        y = 0.0
        h = 1
        while h * f < top and h < 90:
            b = h * f / top * (bins - 1)
            j = int(b)
            g = b - j
            e = (env[k, j] * (1 - g) + env[k, min(j + 1, bins - 1)] * g) * (1 - fr) + (
                env[k + 1, j] * (1 - g) + env[k + 1, min(j + 1, bins - 1)] * g) * fr
            y += s1 * e * phases[h] * h**tilt
            s0, s1 = s1, c2 * s1 - s0
            h += 1
        out[i] = y * a


HOP = 220


def sing(notes, part="s", who=0, vowel="a", breath=0.02, vibrato=1.0, seed=0, glide=0.09, solo=False):
    """One singer. notes = [(start_s, dur_s, midi, dynamic 0..1[, vowel]), ...] in one breath-line.

    Notes that touch are sung legato. Returns mono audio starting at time 0.
    """
    rng = seeded("singer", part, who, seed)
    end = max(s + d for s, d, *_ in notes) + 0.8
    frames = int(end * SR / HOP) + 3
    ft = np.arange(frames) * HOP / SR
    pitch = np.full(frames, float(notes[0][2]))
    amp = np.zeros(frames)
    late = 0.0 if solo else rng.normal(0.02, 0.028)
    pv = [e if len(e) > 4 else (*e, vowel) for e in notes]
    env = None
    scale = 1.0 if solo else float(np.clip(rng.normal(1.0, 0.035), 0.92, 1.08))
    cache = {v: envelope(part, v, who, scale, frames, rng) for v in sorted({e[4] for e in pv})}
    mix = {v: np.zeros(frames) for v in cache}
    prev_end = -9.0
    for i, (s, d, p, dy, v) in enumerate(pv):
        s, tuned = s + late, p + (0 if solo else rng.normal(0, 0.05))
        joined = s - prev_end < 0.06 and i > 0
        k = 1 / (1 + np.exp(np.clip(-(ft - s) / (glide / 4), -60, 60))) if joined else (ft >= s - 0.05).astype(float)
        # Singers scoop up into a first note and lean into the next one.
        base = tuned - (0 if joined else 0.45 * np.exp(-np.maximum(ft - s, 0) / 0.07))
        pitch = pitch * (1 - k) + base * k
        a_in, a_out = (0.10 if solo else 0.22) * (1.25 - 0.5 * dy), 0.16 if solo else 0.32
        up = np.clip((ft - s) / a_in, 0, 1) if not joined else np.clip((ft - s + 0.03) / 0.1, 0, 1)
        nxt = i + 1 < len(pv) and pv[i + 1][0] - (s - late + d) < 0.06
        dn = np.clip((s + d - ft) / a_out + 1, 0, 1) if not nxt else np.clip((s + d - ft) / 0.1 + 0.5, 0, 1)
        shape = 0.86 + 0.14 * np.sin(np.pi * np.clip((ft - s) / max(d, 0.1), 0, 1))
        level = db(-22 * (1 - dy))
        amp = np.maximum(amp, (up * dn) ** 1.4 * shape * level)
        mix[v] = np.maximum(mix[v], np.clip((ft - s) / 0.12 + 0.5, 0, 1) * np.clip((s + d - ft) / 0.12 + 0.5, 0, 1))
        prev_end = s + d
    tot = sum(mix.values()) + 1e-6
    env = sum(cache[v] * (mix[v] / tot)[:, None] for v in cache)
    dead = tot < 1e-3
    if dead.any():
        env[dead] = cache[pv[0][4]][dead]
    since = np.zeros(frames)
    for s, d, *_ in pv:
        on = ft >= s
        since[on] = np.clip((ft[on] - s - 0.25) / 0.7, 0, 1)
    rate, depth = rng.uniform(4.8, 5.8), (0.22 if part in "sa" else 0.17) * vibrato * rng.uniform(0.7, 1.2)
    vib = np.sin(2 * np.pi * np.cumsum(rate * (1 + 0.06 * rng.standard_normal(frames).cumsum() / np.sqrt(np.arange(1, frames + 1)))) * HOP / SR)
    slow = _loose(frames, 0.4 * SR / HOP, 0.05, rng)
    fast = np.convolve(rng.normal(0, 0.05, frames), np.ones(5) / 5, "same")
    f0 = 440 * 2 ** ((pitch + vib * depth * since + slow + fast * 0.6 - 69) / 12)
    # When the note rises above the first formant, singers open the mouth: let the envelope follow.
    amp = amp * (1 + 0.05 * vib * since) * (1 + 0.04 * np.convolve(rng.standard_normal(frames), np.ones(9) / 9, "same"))
    ref = np.sqrt((env**2).sum(axis=1))
    env = env / np.maximum(ref, 1e-9)[:, None] * 2.2
    out = np.zeros(n(end), np.float64)
    signs = rng.choice([-1.0, 1.0], 128)
    _sing(f0, env.astype(np.float64), amp, float(HOP), TOP - 50, signs, 0.0, out)
    out = out.astype(np.float32)
    if breath > 0:
        out += _air(env, amp, len(out), rng, breath)
    return out


def _air(env, amp, length, rng, gain):
    """Breath: noise through the same mouth, tilted upwards."""
    win = 1024
    hop = win // 4
    w = np.hanning(win)
    noise = rng.standard_normal(length + 2 * win)
    out = np.zeros(length + 2 * win)
    f = np.fft.rfftfreq(win, 1 / SR)
    lift = np.clip(f / 2500, 0.05, 2.0) * np.clip((13000 - f) / 4000, 0, 1)
    for at in range(0, length + win, hop):
        k = min(int((at) / HOP), len(amp) - 1)
        if amp[k] < 1e-4:
            continue
        e = np.interp(f, FREQS, env[k], right=float(env[k, -1])) ** 0.6 * lift
        out[at : at + win] += np.fft.irfft(np.fft.rfft(noise[at : at + win] * w) * e, win) * w * amp[k] ** 0.7
    return (out[win // 2 : win // 2 + length] * gain).astype(np.float32)


def section(notes, part, count, seconds, vowel="a", width=0.9, center=0.0, seed=0, **kw) -> np.ndarray:
    """Many singers on one line, each slightly wrong in their own way."""
    rng = seeded("section", part, seed)
    out = np.zeros((n(seconds), 2), np.float32)
    for i in range(count):
        x = sing(notes, part, i, vowel, seed=f"{seed}-{i}", **kw)
        p = float(np.clip(center + width * ((i + 0.5) / count * 2 - 1) + rng.normal(0, 0.06), -1, 1))
        a = (p + 1) * math.pi / 4
        # Those at the back are darker and a little later.
        back = rng.random()
        x = lowpass(x, 9500 - 5500 * back, 1)
        g = db(-3 * back) / math.sqrt(count)
        add(out, np.stack([x * math.cos(a), x * math.sin(a)], 1) * g * 1.414, n(0.012 * back))
    return shelf(out, 5000, -2.0)
