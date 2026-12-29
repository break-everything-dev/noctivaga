"""From a raw take to a finished line. The channel decides where the voice lives."""

from __future__ import annotations

import math

import numpy as np
from scipy.signal import resample_poly

from lib import space, synth
from lib.core import SR, add, bandpass, compress, db, fade, fit, follow, highpass, limit, loudness, lowpass, n, peak, saturate, shelf, stereo, to_db
from lib.sampler import read_at

LUFS = -19.0
LEAD = 0.25  # seconds of light before an aether line speaks
ROOMS = {"ch0": ("meadow", -21), "ch1": ("tower", -17), "ch3": ("vast", -27), "ch5": ("hollow", -21), "ch6": ("vast", -28), "ch7": ("vast", -26), "ch8": ("hall", -22)}


def bring(x, sr):
    """To 44.1 kHz mono."""
    if sr != SR:
        g = math.gcd(sr, SR)
        x = resample_poly(x, SR // g, sr // g)
    return x.astype(np.float32)


def trimmed(x, start, end, head=0.04, tail=0.16):
    a, b = max(0, n(start - head)), min(len(x), n(end + tail))
    return fade(x[a:b], 0.012, min(0.09, tail))


def cut_dead(x, at):
    """Stopped by something that does not wait for the end of a word."""
    y = x[: n(at)].copy()
    k = n(0.004)
    y[-k:] *= np.linspace(1, 0, k)
    return y


def deess(x, amount=5.0):
    s = bandpass(x, 5200, 10500, 2)
    e = to_db(follow(s, 6)) - to_db(follow(x, 40))
    g = np.clip((e + 11) * 0.6, 0, amount)
    return x - s * (1 - 10 ** (-g / 20)).astype(np.float32)


def polish(x, female):
    x = highpass(x, 95 if female else 62)
    x = peak(x, 300, -1.8, 0.9)
    x = peak(x, 3400, 1.6, 0.8)
    x = shelf(x, 9500, 1.5)
    x = deess(x)
    x = compress(x, to_db(np.sqrt(np.mean(x**2)) + 1e-9) + 1.5, 2.3, 0.008, 0.14)
    return x


def tone(x, lufs=LUFS):
    for _ in range(3):  # a whisper is all peaks: what the limiter takes off is given back
        have = loudness(x)
        if not math.isfinite(have):
            break
        x = limit(x * db(lufs - have), -1.5)
        if loudness(x) > lufs - 0.7:
            break
    return limit(x, -1.5)


def spoken(x, female, chapter):
    x = polish(x, female)
    room, wet = ROOMS.get(chapter, ("vast", -27))
    y = np.pad(x, (0, n(0.4)))
    w = space.reverb(y, room, tail=False).mean(axis=1)
    return fade(y + w * db(wet), 0, 0.35)


def thought(x, female, _):
    """Inside his head: nearer than anybody stands."""
    x = polish(x, female)
    x = peak(x, 135 if not female else 210, 2.2, 0.8)
    return compress(x, to_db(np.sqrt(np.mean(x**2)) + 1e-9) - 1, 1.8, 0.004, 0.1)


def shift(x, semis):
    """Granular pitch shift for the shimmer only (never for a voice in front)."""
    r = 2 ** (semis / 12)
    g, h = n(0.06), n(0.015)
    out = np.zeros(len(x) + g, np.float32)
    w = np.hanning(g).astype(np.float32)
    st = np.stack([x, x], 1)
    for at in range(0, len(x), h):
        add(out, read_at(st, at + np.arange(g) * r)[:, 0] * w, at, 0.5)
    return out[: len(x)]


def aether(x, female, _):
    """Mind-speech. Thin, close, with no room at all; and around it, light that arrives a moment before
    the words do. The front voice stays plain, so that every word can be understood."""
    x = polish(x, female)
    x = shelf(highpass(x, 170, 1), 420, -3.0, high=False)
    # The next line waits for the end of the file, so the light may linger but not for long.
    y = np.pad(x, (n(LEAD), n(1.0)))
    up = highpass(shift(y, 12), 700)
    glow = space.reverb(up * 0.5 + highpass(y, 350) * 0.6, "aether", tail=False)
    before = space.reverb(highpass(y, 400)[::-1].copy(), "aether", tail=False)[::-1]
    out = stereo(y) * 1.0 + glow * db(-15) + before * db(-21)
    for d, cents, p in ((0.017, 6, -1), (0.026, -7, 1)):
        c = np.zeros(len(y), np.float32)
        add(c, shift(y, cents / 100), n(d), 1.0)
        out[:, 0 if p < 0 else 1] += highpass(c, 500) * db(-15)
    lead = n(LEAD)
    out[:lead] *= np.linspace(0, 1, lead).astype(np.float32)[:, None]
    return fade(out, 0.0, 0.95)


def false(x, female, _):
    """The best-recorded voice in the game. No room, no breath, nothing out of place."""
    x = polish(x, female)
    e = to_db(follow(x, 25))
    top = np.percentile(e, 90)
    gate = np.clip((e - (top - 27)) / 7, 0, 1).astype(np.float32)
    k = np.hanning(n(0.03))
    gate = np.convolve(gate, k / k.sum(), "same").astype(np.float32)
    x = compress(x * gate, top - 12, 4.5, 0.004, 0.09)
    x = shelf(peak(x, 210, 1.5, 0.8), 8000, 1.5)
    # Exactly the same voice twice, a hair apart: a little too complete.
    c = np.zeros(len(x), np.float32)
    add(c, shift(x, 0.05), n(0.011))
    return highpass(np.stack([x + c * db(-19), x - c * db(-19)], 1), 110)


def record(x, female, _):
    """Read into an old instrument, and out of it again."""
    x = polish(x, female)
    m = len(x)
    t = np.arange(m) / SR
    pos = np.arange(m) + SR * (0.0011 * np.sin(2 * math.pi * 0.62 * t) + 0.00011 * np.sin(2 * math.pi * 6.1 * t))
    x = read_at(np.stack([x, x], 1), np.clip(pos, 0, m - 1))[:, 0]
    y = bandpass(x, 210, 4600, 2)
    y = peak(peak(y, 900, 3.0, 1.2), 2100, 3.0, 1.4)
    y = saturate(y * 2.2, 5) * 0.5
    y = np.pad(y, (0, n(0.6)))
    rng = np.random.default_rng(len(y))
    lev = np.sqrt(np.mean(y**2)) + 1e-9
    hiss = bandpass(rng.standard_normal(len(y)).astype(np.float32), 800, 5200) * lev * db(-33)
    ticks = (rng.random(len(y)) > 0.99994) * rng.normal(0, 1, len(y)) * lev * 2.2
    y = y + hiss + bandpass(ticks.astype(np.float32), 700, 5000)
    w = space.reverb(y, "tower", tail=False).mean(axis=1)
    return fade(y + w * db(-20), 0.05, 0.4)


def hail(x, female, _):
    """Out of the side of the Pyramid, across miles. Slow air, and the hills give it back."""
    x = polish(x, female)
    x = saturate(peak(highpass(x, 130), 1700, 3.5, 0.8) * 1.6, 4)
    y = np.pad(x, (0, n(1.9)))
    out = stereo(lowpass(y, 6200, 1)) * 0.8
    for d, g, p, c in ((0.31, -9, -0.7, 2600), (0.52, -12, 0.8, 1900), (0.94, -16, -0.4, 1200)):
        e = np.zeros(len(y), np.float32)
        add(e, lowpass(x, c, 1), n(d), db(g))
        out += np.stack([e * (1 - max(0, p)), e * (1 + min(0, p))], 1)
    return fade(out + highpass(space.reverb(y, "vast", tail=False), 180) * db(-9), 0.0, 1.8)


TREAT = {"spoken": spoken, "thought": thought, "aether": aether, "record": record, "hail": hail}


def finish(x, sr, speaker, channel, chapter):
    female = speaker in ("naani", "mirdath", "false_voice")
    x = bring(x, sr)
    f = false if speaker == "false_voice" else TREAT[channel]
    return tone(f(x, female, chapter))
