"""Shared signal helpers: levels, filters, dynamics and file output.

Everything in the pipeline is float32, 44.1 kHz, shape (samples, channels).
"""

from __future__ import annotations

import math
import zlib
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

SR = 44100
REPO = Path(__file__).resolve().parents[3]
CACHE = REPO / "build" / "audio"


def seeded(*key) -> np.random.Generator:
    """A random generator that depends only on its key, so every render repeats exactly."""
    return np.random.default_rng(zlib.crc32("|".join(map(str, key)).encode()))


def db(x: float) -> float:
    return 10.0 ** (x / 20.0)


def to_db(x) -> float:
    return 20.0 * np.log10(np.maximum(x, 1e-9))


def n(seconds: float) -> int:
    return int(round(seconds * SR))


def tt(seconds: float) -> np.ndarray:
    return np.arange(n(seconds), dtype=np.float64) / SR


def stereo(x: np.ndarray) -> np.ndarray:
    x = np.asarray(x, dtype=np.float32)
    return np.stack([x, x], axis=1) if x.ndim == 1 else x


def mono(x: np.ndarray) -> np.ndarray:
    return x if x.ndim == 1 else x.mean(axis=1)


def pan(x: np.ndarray, p: float) -> np.ndarray:
    """Equal-power balance, -1 left to 1 right. Stereo sources keep their width."""
    x = stereo(x)
    a = (p + 1) * math.pi / 4
    return x * np.array([math.cos(a), math.sin(a)], dtype=np.float32) * math.sqrt(2)


def add(dst: np.ndarray, src: np.ndarray, at: int, gain: float = 1.0) -> None:
    """Mix src into dst at a sample offset, clipping whatever falls outside."""
    if at < 0:
        src, at = src[-at:], 0
    m = min(len(src), len(dst) - at)
    if m > 0:
        dst[at : at + m] += src[:m] * gain


def fit(x: np.ndarray, length: int) -> np.ndarray:
    if len(x) >= length:
        return x[:length]
    pad = [(0, length - len(x))] + [(0, 0)] * (x.ndim - 1)
    return np.pad(x, pad)


# --- filters ---------------------------------------------------------------


def _sos(x, sos, zero_phase=False):
    f = signal.sosfiltfilt if zero_phase else signal.sosfilt
    return f(sos, x, axis=0).astype(np.float32)


def lowpass(x, hz, order=2):
    return _sos(x, signal.butter(order, min(hz, SR * 0.49), "low", fs=SR, output="sos"))


def highpass(x, hz, order=2):
    return _sos(x, signal.butter(order, hz, "high", fs=SR, output="sos"))


def bandpass(x, lo, hi, order=2):
    return _sos(x, signal.butter(order, [lo, min(hi, SR * 0.49)], "band", fs=SR, output="sos"))


def _biquad(b0, b1, b2, a0, a1, a2):
    return np.array([[b0 / a0, b1 / a0, b2 / a0, 1.0, a1 / a0, a2 / a0]])


def peak(x, hz, gain_db, q=1.0):
    a, w = 10 ** (gain_db / 40), 2 * math.pi * hz / SR
    al, c = math.sin(w) / (2 * q), math.cos(w)
    return _sos(x, _biquad(1 + al * a, -2 * c, 1 - al * a, 1 + al / a, -2 * c, 1 - al / a))


def shelf(x, hz, gain_db, high=True):
    a, w = 10 ** (gain_db / 40), 2 * math.pi * hz / SR
    c, s = math.cos(w), math.sin(w)
    al = s / 2 * math.sqrt(2.0)
    k = 2 * math.sqrt(a) * al
    g = 1 if high else -1
    return _sos(
        x,
        _biquad(
            a * ((a + 1) + g * (a - 1) * c + k),
            -2 * g * a * ((a - 1) + g * (a + 1) * c),
            a * ((a + 1) + g * (a - 1) * c - k),
            (a + 1) - g * (a - 1) * c + k,
            2 * g * ((a - 1) - g * (a + 1) * c),
            (a + 1) - g * (a - 1) * c - k,
        ),
    )


def reson(x, hz, bw):
    """Unity-peak two-pole resonator: one formant, or one mode of a struck body."""
    r = math.exp(-math.pi * bw / SR)
    th = 2 * math.pi * hz / SR
    b0 = (1 - r) * math.sqrt(1 - 2 * r * math.cos(2 * th) + r * r)
    return _sos(x, np.array([[b0, 0, 0, 1, -2 * r * math.cos(th), r * r]]))


def allpass(x, delay, g):
    b = np.zeros(delay + 1)
    a = np.zeros(delay + 1)
    b[0], b[delay], a[0], a[delay] = -g, 1, 1, -g
    return signal.lfilter(b, a, x, axis=0).astype(np.float32)


# --- envelopes -------------------------------------------------------------


def curve(points, length: int, smooth: float = 0.0) -> np.ndarray:
    """Piecewise-linear automation from [(seconds, value), ...]."""
    ts, vs = zip(*points)
    y = np.interp(np.arange(length) / SR, ts, vs)
    if smooth > 0:
        k = max(3, n(smooth) | 1)
        w = np.hanning(k + 2)[1:-1]
        y = np.convolve(np.pad(y, k // 2, mode="edge"), w / w.sum(), "valid")
    return y.astype(np.float32)


def fade(x: np.ndarray, t_in: float = 0.0, t_out: float = 0.0) -> np.ndarray:
    x = x.copy()
    for t, side in ((t_in, 0), (t_out, 1)):
        k = min(n(t), len(x))
        if k > 1:
            w = np.sin(np.linspace(0, math.pi / 2, k)) ** 2
            w = w.astype(np.float32)[:, None] if x.ndim == 2 else w.astype(np.float32)
            if side == 0:
                x[:k] *= w
            else:
                x[-k:] *= w[::-1]
    return x


def env_ad(length: int, attack: float, decay: float, power: float = 1.0) -> np.ndarray:
    """Fast rise, exponential fall (decay = seconds to -60 dB)."""
    t = np.arange(length) / SR
    e = np.exp(-6.9078 * np.maximum(t - attack, 0) / decay) ** power
    return (e * np.clip(t / max(attack, 1e-4), 0, 1)).astype(np.float32)


def follow(x: np.ndarray, ms: float = 20.0) -> np.ndarray:
    """RMS envelope of a signal."""
    p = np.square(mono(x).astype(np.float64))
    k = max(1, n(ms / 1000))
    c = np.cumsum(np.pad(p, (k // 2 + 1, k - k // 2 - 1)))
    return np.sqrt(np.maximum(c[k:] - c[:-k], 0) / k)[: len(p)] if len(c) > k else np.sqrt(p)


# --- dynamics and levels ----------------------------------------------------


def loudness(x: np.ndarray) -> float:
    """Integrated LUFS (gated); short sounds are padded so that they can be measured at all."""
    import pyloudnorm

    y = stereo(x).astype(np.float64)
    if len(y) < n(0.45):
        y = np.pad(y, [(0, n(0.45) - len(y)), (0, 0)])
    v = pyloudnorm.Meter(SR).integrated_loudness(y)
    # pyloudnorm sums channels; a mono signal played on both speakers reads 3 dB higher than the file.
    return float(v - (3.0103 if np.asarray(x).ndim == 1 else 0.0))


def true_peak(x: np.ndarray) -> float:
    x = np.asarray(x)
    best = 0.0
    step = SR * 20
    for i in range(0, len(x), step):
        seg = x[max(0, i - 64) : i + step + 64]
        best = max(best, float(np.abs(signal.resample_poly(seg, 4, 1, axis=0)).max()))
    return float(to_db(best))


def limit(x: np.ndarray, ceiling_db: float = -1.0, look: float = 0.004, release: float = 0.12):
    """Transparent look-ahead peak limiter (gain is smoothed, never clipped)."""
    from numba import njit

    c = db(ceiling_db)
    p = np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1)
    if p.max() <= c:
        return x
    k = n(look)
    from scipy.ndimage import maximum_filter1d

    need = np.minimum(1.0, c / np.maximum(maximum_filter1d(p, 2 * k + 1), 1e-9))

    @njit(cache=False)
    def rel(g, a):
        y = np.empty_like(g)
        s = 1.0
        for i in range(len(g)):
            s = g[i] if g[i] < s else s + (g[i] - s) * a
            y[i] = s
        return y

    g = rel(need, 1 - math.exp(-1 / (release * SR)))
    w = np.hanning(2 * k + 3)[1:-1]
    g = np.convolve(np.pad(g, k, mode="edge"), w / w.sum(), "valid")
    g = np.minimum(g, 1.0).astype(np.float32)
    return x * (g if x.ndim == 1 else g[:, None])


def compress(x, threshold_db, ratio, attack=0.01, release=0.15, makeup_db=0.0, side=None):
    from numba import njit

    e = to_db(follow(x if side is None else side, 5))
    over = np.maximum(e - threshold_db, 0) * (1 - 1 / ratio)

    @njit(cache=False)
    def ar(v, a, r):
        y = np.empty_like(v)
        s = 0.0
        for i in range(len(v)):
            s += (v[i] - s) * (a if v[i] > s else r)
            y[i] = s
        return y

    g = ar(over, 1 - math.exp(-1 / (attack * SR)), 1 - math.exp(-1 / (release * SR)))
    g = (10 ** ((makeup_db - g) / 20)).astype(np.float32)
    return x * (g if x.ndim == 1 else g[:, None])


def saturate(x, drive_db):
    """Gentle odd-harmonic warmth, level-matched for small signals."""
    d = db(drive_db)
    return (np.tanh(x * d) / d).astype(np.float32)


def level(x, lufs=None, peak_db=None, ceiling_db=-1.0):
    """Bring a sound to a loudness or a peak, then keep it under the ceiling."""
    if lufs is not None:
        have = loudness(x)
        if math.isfinite(have):
            x = x * db(lufs - have)
    if peak_db is not None:
        x = x * db(peak_db - to_db(np.abs(x).max()))
    return limit(x, ceiling_db)


# --- files -------------------------------------------------------------------


def load(path, sr: int = SR) -> np.ndarray:
    x, r = sf.read(str(path), dtype="float32", always_2d=False)
    if r != sr:
        g = math.gcd(r, sr)
        x = signal.resample_poly(x, sr // g, r // g, axis=0).astype(np.float32)
    return x


def save_ogg(path, x: np.ndarray, quality: float = 0.4) -> Path:
    """Ogg Vorbis. Written in blocks because libsndfile overflows its stack on one long write."""
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    x = np.clip(np.nan_to_num(x), -1, 1).astype(np.float32)
    ch = 1 if x.ndim == 1 else x.shape[1]
    with sf.SoundFile(
        str(path), "w", SR, ch, format="OGG", subtype="VORBIS", compression_level=1 - quality
    ) as f:
        for i in range(0, len(x), 65536):
            f.write(x[i : i + 65536])
    return path


def save_wav(path, x):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    sf.write(str(path), x, SR, subtype="PCM_24")
    return path
