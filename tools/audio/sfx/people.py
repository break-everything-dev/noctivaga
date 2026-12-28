"""Crowds, and Naani's small sounds. Voices come from the invented cast (voice/), never from a person."""

from __future__ import annotations

import math

import numpy as np

from lib import space, synth
from lib.core import CACHE, SR, add, bandpass, curve, db, env_ad, fade, follow, highpass, load, lowpass, n, seeded, tt

from . import bed, sound
from .beasts import slow, unit
from .foley import _mouth, thump
from .sources import clip, pick, repitch

EFFORTS = CACHE / "voice" / "efforts"


def hers(name, i):
    """A take of Naani's (voice/efforts.py) if it exists."""
    fs = sorted(EFFORTS.glob(f"naani_{name}_*.wav"))
    return load(fs[i % len(fs)]) if fs else None


HER = dict(pitch=0.02, reach=35.0, size=5.0, bus="Voice")


def _breathy(rng, seconds, shape, f1=760, f2=1900, voice=0.0, hz=230):
    x = _mouth(rng, seconds, f1, f2, 1.2)
    if voice:
        f = hz * (1 + 0.08 * np.sin(np.linspace(0, math.pi, n(seconds))))
        ph = 2 * math.pi * np.cumsum(f) / SR
        v = sum(np.sin(k * ph) / k**1.3 for k in range(1, 14)).astype(np.float32)
        x = x + voice * (bandpass(v, f1 * 0.8, f1 * 1.2, 1) + 0.6 * bandpass(v, f2 * 0.85, f2 * 1.15, 1) + 0.3 * lowpass(v, 420))
    return x * shape


@sound("naani_gasp", 4, db=-10.0, tail=0.05, **HER)
def _(i, rng):
    x = hers("gasp", i)
    return x if x is not None else _breathy(rng, 0.42, curve([(0, 0), (0.24, 1), (0.34, 0.6), (0.42, 0)], n(0.42), 0.02), 900, 2300, 0.15, 270)


@sound("naani_struggle", 4, db=-9.0, tail=0.1, **HER)
def _(i, rng):
    x = hers("struggle", i)
    return x if x is not None else _breathy(rng, 0.5, env_ad(n(0.5), 0.05, 0.55), 620, 1500, 0.5, 215 + 15 * i)


@sound("naani_cry", 4, db=-5.0, tail=0.1, **HER)
def _(i, rng):
    x = hers("cry", i)
    return x if x is not None else _breathy(rng, 0.55, env_ad(n(0.55), 0.02, 0.6), 850, 1700, 1.0, 330 + 20 * i)


@sound("naani_throw", 4, db=-11.0, tail=0.05, **HER)
def _(i, rng):
    x = hers("throw", i)
    return x if x is not None else _breathy(rng, 0.32, env_ad(n(0.32), 0.03, 0.3), 700, 1600, 0.35, 245)


@sound("naani_breath_faint", 4, db=-18.0, tail=0.1, **{**HER, "reach": 12.0, "size": 2.5})
def _(i, rng):
    """She is alive. It takes some listening."""
    x = np.zeros(n(2.6), np.float32)
    add(x, _breathy(rng, 0.9, np.sin(np.linspace(0, math.pi, n(0.9))).astype(np.float32) ** 1.5, 980, 2700), 0, 0.5)
    add(x, _breathy(rng, 1.2, np.sin(np.linspace(0, math.pi, n(1.2))).astype(np.float32) ** 1.3 * np.linspace(1, 0.3, n(1.2)).astype(np.float32), 640, 1700), n(1.1), 0.7)
    return x


@sound("naani_falls", 2, db=-8.0, tail=0.2, **{**HER, "bus": "SFX"})
def _(i, rng):
    x = np.zeros(n(1.3), np.float32)
    cloth = bandpass(rng.standard_normal(n(0.8)).astype(np.float32), 180, 2200) * np.exp(-(((tt(0.8) - 0.3) / 0.16) ** 2)).astype(np.float32)
    add(x, cloth, 0, 0.35)
    add(x, thump(74, 0.06), n(0.32), 0.7)
    add(x, thump(60, 0.09), n(0.52), 0.8)
    add(x, lowpass(pick((335181,), i, 0.4), 1800), n(0.5), 0.35)
    return x


def _hum_piece(k):
    f = CACHE / "hum" / f"naani_{1 + k % 2}.wav"
    return load(f) if f.exists() else None


@sound("naani_hum", 4, db=-15.0, tail=0.05, caption="caption.hum", **{**HER, "pitch": 0.0})
def _(i, rng):
    """Walking, she hums some of it, and stops where it stops. Pieces of the same half, never more."""
    from lib import choir
    from score import theme as T
    from score.kit import sung

    x = _hum_piece(i)
    if x is None:
        x = choir.sing(sung(T.bars(T.HALF), vowel="m", dyn=0.6), "s", 0, "m", breath=0.05, vibrato=0.6, seed=f"n{i}", solo=True)
    bar = 3.6
    a, b = ((0, 14.4), (2 * bar, 14.4), (0, 2 * bar - 0.4), (3 * bar - 1.8, 14.4))[i]
    return fade(x[n(a) : n(b)], 0.04, 0.05)


@sound("hum_half", 1, db=-6.0, tail=0.03, caption="caption.hum", bus="Aether", pitch=0.0)
def _(i, rng):
    """Night nine, across the dark: 'That's all there is of it.' Before ch1_560."""
    x = _hum_piece(0)
    if x is None:
        return _hers_far(rng)
    return _veil(x)


def _hers_far(rng):
    from lib import choir
    from score import theme as T
    from score.kit import sung

    return _veil(choir.sing(sung(T.bars(T.HALF), vowel="m", dyn=0.6), "s", 0, "m", breath=0.05, vibrato=0.6, seed="far", solo=True))


def _veil(x):
    y = np.pad(highpass(x, 170), (n(0.3), n(0.4)))
    glow = space.reverb(highpass(y, 350), "aether", tail=False)
    # It breaks off, and so does the light around it.
    out = np.stack([y, y], 1) + glow * db(-13)
    out[len(x) + n(0.3) :] *= np.exp(-tt(0.4) / 0.07).astype(np.float32)[: len(out) - len(x) - n(0.3), None]
    return out


# --- crowds ---------------------------------------------------------------------------------


def _words():
    f = CACHE / "voice" / "crowd" / "words.npz"
    return dict(np.load(f)) if f.exists() else None


def murmur(rng, seconds, density, room="vast", wet=0, dull=2200):
    """People talking too far away to be understood: their own syllables, in no order."""
    w = _words()
    m = n(seconds)
    out = np.zeros((m, 2), np.float32)
    if w:
        keys = list(w)
        for _ in range(int(seconds * density)):
            x = w[keys[int(rng.integers(len(keys)))]]
            x = repitch(x, 2 ** (rng.normal(0, 1.6) / 12))
            x = x[:: 1 if rng.random() < 0.7 else -1] / (np.abs(x).max() + 1e-9) * 0.3
            p = (rng.uniform(-1, 1) + 1) * math.pi / 4
            add(out, np.stack([x * math.cos(p), x * math.sin(p)], 1).astype(np.float32), int(rng.integers(0, max(1, m - len(x)))), rng.uniform(0.2, 1.0))
    for id, g in ((260123, 0.5), (260122, 0.35)):
        b = lowpass(unit(clip(id, 0.6)), 1500)
        b = np.tile(synth.seamless(b, 1.5), int(seconds / 15) + 2)[:m]
        out += np.stack([b, np.roll(b, n(2.7))], 1) * g * 0.3
    out = lowpass(highpass(out, 130), dull, 1)
    return out * 0.5 + space.reverb(out, room, tail=False) * db(wet)


@bed("crowd_far", 60, -33)
def _(s, rng):
    """A murmur coming down from millions. Goodbye and come back are the same sound."""
    x = murmur(rng, s + 5, 60, dull=1100, wet=3)
    return synth.seamless(x * (0.75 + 0.25 * synth.wander(len(x), 0.12, rng))[:, None], 5.0)


@sound("crowd_far", 1, tail=2.0, db=-6.0, pitch=0.0, reach=2500.0, size=300.0, caption="caption.crowd_far")
def _(i, rng):
    """The same murmur rising once, ten seconds, over the bed of the same name."""
    x = murmur(rng, 11, 60, dull=1300, wet=2).mean(axis=1)
    return x * curve([(0, 0), (3, 1), (6, 0.8), (11, 0)], len(x), 0.5)


@bed("crowd_hall", 50, -28)
def _(s, rng):
    return synth.seamless(murmur(rng, s + 5, 35, "hall", -4, 3600), 5.0)


@sound("crowd_cheer", 2, peak=-1.5, db=3.0, tail=3.0, pitch=0.02, reach=3000.0, size=400.0, caption="caption.shout", quality=0.45)
def _(i, rng):
    """A shout from all that country."""
    s = 11.0
    a = unit(clip((397434, 267247)[i], 0.0))
    a = np.tile(a, 3)[: n(s)]
    b = unit(clip(397435, 0.0))
    b = np.tile(b, 2)[: n(s)]
    e = curve([(0, 0), (0.5, 0.8), (1.6, 1.0), (5, 0.7), (s, 0)], n(s), 0.3)
    x = np.stack([a * 0.8 + repitch(np.tile(b, 2), 0.84)[: n(s)] * 0.6, b * 0.8 + repitch(np.tile(a, 2), 0.8)[: n(s)] * 0.6], 1) * e[:, None]
    x = np.concatenate([x, np.zeros((n(6), 2), np.float32)])
    x = lowpass(highpass(x, 120), 5200, 1)
    return x * 0.6 + space.reverb(x, "vast", tail=False) * db(-2)


@sound("crowd_gasp", 2, db=-4.0, tail=1.0, pitch=0.02, reach=600.0, size=80.0)
def _(i, rng):
    x = unit(clip((333412, 324895)[i], 0.6))[: n(3.0)]
    x = np.pad(x, (0, n(4)))
    return np.stack([x, np.roll(x, n(0.021))], 1) * 0.6 + space.reverb(x, "vast", tail=False) * db(-3)


@sound("crowd_weep", 1, loop=True, db=-12.0, pitch=0.0, reach=300.0, size=40.0)
def _(i, rng):
    """Millions, trying to do it quietly."""
    s = 24.0
    x = np.zeros((n(s + 3), 2), np.float32)
    for k in range(170):
        d = rng.uniform(0.25, 0.6)
        v = rng.random()
        y = _breathy(rng, d, env_ad(n(d), 0.04, d), rng.uniform(600, 950), rng.uniform(1400, 2300), 0.35 * (v > 0.55), rng.uniform(140, 330))
        p = (rng.uniform(-1, 1) + 1) * math.pi / 4
        add(x, np.stack([y * math.cos(p), y * math.sin(p)], 1), int(rng.integers(0, n(s + 2))), rng.uniform(0.1, 0.6))
    x = x * 0.3 + space.reverb(x, "vast", tail=False)
    return synth.seamless(x, 3.0)


@sound("one_fist", 1, db=2.0, tail=2.0, pitch=0.0, reach=3000.0, size=500.0, caption="caption.choir_one")
def _(i, rng):
    """One window, one fist, the whole Word, unsteady but all there. After ch7_130 or ch7_140."""
    from lib.sampler import hit
    from lib.score import WORD

    x = np.zeros(n(9), np.float32)
    for k, (t, w) in enumerate(WORD):
        y = hit("bdrum", k, "v3").mean(axis=1)[: n(1.5)]
        add(x, y, n(max(0, t + (0.0, 0.03, -0.015, 0.02)[k])), 0.45 if w < 0.7 else 0.9)
        add(x, synth.modal([310, 720, 1330], [1, 0.6, 0.4], [0.2, 0.12, 0.08], 0.4), n(max(0, t + (0.0, 0.03, -0.015, 0.02)[k])), 0.12 if w < 0.7 else 0.25)
    return x * 0.5 + space.reverb(x, "vast", tail=False).mean(axis=1) * db(-2)


@sound("millions_beat", 2, peak=-1.0, db=4.0, tail=2.0, pitch=0.0, reach=5000.0, size=900.0, caption="caption.choir_all")
def _(i, rng):
    """One figure of the Word on ten million fists, for a moment without music. 3.6 s and its ring."""
    from lib.sampler import hit
    from lib.score import WORD

    x = np.zeros((n(11), 2), np.float32)
    for t, w in WORD:
        for k in range(70):
            y = hit(("ethnic", "bdrum", "tenor", "ethnic_hand")[k % 4], int(rng.integers(40)))[: n(1.6)]
            p = rng.uniform(-0.95, 0.95)
            add(x, y * np.array([1 - max(0, p), 1 + min(0, p)], np.float32), n(max(0, t + rng.normal(0.01, 0.028))), (0.35 if w < 0.7 else 1.0) * rng.uniform(0.15, 0.6))
        add(x, np.repeat(thump(31, 0.5, 2.0, 0.8)[:, None], 2, 1), n(t), 0.5 if w < 0.7 else 3.0)
    return x * 0.5 + space.reverb(x, "vast", tail=False) * db(-1)
