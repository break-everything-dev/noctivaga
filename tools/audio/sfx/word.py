"""The Master-Word. The most important sound in the game.

Heavy: a great soft drum on A, with a bloom of glass above it. Light: a fifth higher, small, quick,
like a foot finding one stair fewer than it expected. Both are tuned to the score, so the player's
own beats always belong to the music.
"""

from __future__ import annotations

import math

import numpy as np

from lib import choir, space, synth
from lib.core import SR, add, db, env_ad, fade, highpass, lowpass, n, seeded, tt
from lib.score import WORD

from . import sound
from .sources import events


def beat(weight: str, i: int, air: float = 1.0, body: float = 1.0, seconds=3.2) -> np.ndarray:
    rng = seeded("beat", weight, i)
    heavy = weight == "heavy"
    f = 110.0 if heavy else 164.81
    t = tt(seconds)
    # The skin: pitch settles as the drum relaxes.
    drop = 1 + (0.34 if heavy else 0.2) * np.exp(-t / (0.022 if heavy else 0.014))
    ph = 2 * math.pi * np.cumsum(f * drop) / SR
    y = np.sin(ph) * np.exp(-t / (0.42 if heavy else 0.17))
    if heavy:
        y += 0.85 * np.sin(ph / 2) * np.exp(-t / 0.55)
    y += 0.35 * np.sin(1.504 * ph + 0.4) * np.exp(-t / (0.2 if heavy else 0.09))
    y += 0.16 * np.sin(2.01 * ph) * np.exp(-t / (0.3 if heavy else 0.12))
    knock = lowpass(rng.standard_normal(len(t)).astype(np.float32), 900 if heavy else 1700, 2) * np.exp(-t / 0.009)
    y = (y + 1.6 * knock) * body
    y *= np.clip(t / 0.0025, 0, 1)
    # The bloom: it opens after the blow, which is what makes it tender.
    glass = np.zeros(len(t))
    for k, (m, g) in enumerate(((4, 1.0), (6, 0.7), (8, 0.55), (12, 0.25), (16.02, 0.12)) if heavy else ((4, 1.0), (6, 0.5), (8, 0.6), (12, 0.2))):
        for d in (-1, 1):
            hz = f * m * 2 ** (d * rng.uniform(1.5, 4) / 1200)
            glass += g * np.sin(2 * math.pi * hz * t + rng.uniform(0, 6.28)) * np.exp(-t / ((1.1 if heavy else 0.45) / (1 + 0.25 * k)))
    glass *= (1 - np.exp(-t / (0.06 if heavy else 0.02))) * 0.075 * air
    dry = (y * 0.8 + glass).astype(np.float32)
    wet = space.reverb(highpass(dry, 90), "aether", tail=False).mean(axis=1)
    out = dry + wet * db(-13 if heavy else -15) * air
    return fade(out * (1.0 if heavy else 0.5), 0.0, 0.8)


def figure(heavy, light, pattern=WORD, seconds=5.6, gains=(1.0, 0.92, 1.0, 1.0)) -> np.ndarray:
    out = np.zeros(n(seconds), np.float32)
    for k, (t, w) in enumerate(pattern):
        add(out, light if w < 0.7 else heavy, n(t), gains[min(k, 3)])
    return out


def _off(x, seconds):
    """Distance: more room than sound, but the blow itself must stay readable."""
    x = np.pad(x, (0, max(0, n(seconds) - len(x))))
    return x + space.reverb(x, "vast", tail=False).mean(axis=1) * db(-7)


GAME = dict(bus="Aether", pitch=0.0, reach=400.0, size=40.0)


@sound("aether_heavy", 3, tail=0.4, **GAME)
def _(i, rng):
    return beat("heavy", i)


@sound("aether_light", 3, tail=0.3, **{**GAME, "db": -1.0})
def _(i, rng):
    return beat("light", i)


@sound("aether_miss", 2, tail=0.3, bus="Aether", db=-8.0, pitch=0.02)
def _(i, rng):
    """The beat falls out of step: a dull skin, no bloom, and a breath of air going out."""
    x = beat("heavy", 20 + i, air=0.0, seconds=1.0)
    air = lowpass(highpass(rng.standard_normal(n(0.9)).astype(np.float32), 300), 1500) * env_ad(n(0.9), 0.12, 0.8)
    return lowpass(x[: n(0.9)], 220) * np.exp(-tt(0.9) / 0.12).astype(np.float32) * 1.4 + air * 0.05


@sound("aether_heavy_far", 3, tail=0.6, **{**GAME, "db": -8.0})
def _(i, rng):
    x = lowpass(beat("heavy", i), 620, 1)
    return _off(x, 6)


@sound("aether_light_far", 3, tail=0.6, **{**GAME, "db": -11.0})
def _(i, rng):
    x = lowpass(beat("light", i), 760, 1)
    return _off(x, 5)


def _her(weight, i):
    """Her beat has a thread of breath and voice in it. You would know it anywhere."""
    x = beat(weight, 40 + i, air=0.7)
    note = 69 if weight == "heavy" else 76
    v = choir.sing([(0.02, 0.9 if weight == "heavy" else 0.28, note, 0.6)], "s", 0, "u", breath=0.16, vibrato=0.3, solo=True, seed=f"her{i}")
    v = space.reverb(v, "aether", tail=False).mean(axis=1) * 0.5 + v * 0.5
    y = x.copy()
    add(y, fade(v, 0.03, 0.4), 0, 0.055)
    return y


@sound("word_her_heavy", 2, tail=0.4, **GAME)
def _(i, rng):
    return _her("heavy", i)


@sound("word_her_light", 2, tail=0.3, **{**GAME, "db": -1.0})
def _(i, rng):
    return _her("light", i)


@sound("word_her_far", 2, tail=0.8, **{**GAME, "db": -12.0, "caption": "caption.word_faint"})
def _(i, rng):
    """The whole Word, from the other side of the world. Felt in the teeth."""
    x = figure(_her("heavy", i), _her("light", i), seconds=6)
    near = np.pad(lowpass(x, 900, 1), (0, n(3)))
    return near + space.reverb(near, "vast", tail=False).mean(axis=1) * db(-10)


@sound("word_true", 1, tail=0.8, **{**GAME, "caption": "caption.word_true"})
def _(i, rng):
    return figure(beat("heavy", 0), beat("light", 0))


@sound("word_hollow", 1, tail=0.8, **{**GAME, "caption": "caption.word_hollow"})
def _(i, rng):
    """Right in every way, but for the one thing that it cannot do."""
    return figure(beat("heavy", 60), None, [(0, 1), (0.9, 1), (1.8, 1)])


@sound("word_stumbling", 1, tail=0.8, **{**GAME, "caption": "caption.word_stumbling"})
def _(i, rng):
    return figure(beat("heavy", 60), beat("light", 60), [(0, 1), (0.9, 1), (1.2, 0.4), (1.5, 0.4), (1.8, 1)])


# --- her stone -----------------------------------------------------------------


def knock(weight: str) -> np.ndarray:
    """A stone the size of a fist on rock. One fixed take for each weight: it must be recognised
    eighty minutes later, so it never varies."""
    rng = seeded("her stone", weight)
    heavy = weight == "heavy"
    base = 640 if heavy else 905
    ratios = np.array([1, 1.62, 2.21, 2.93, 3.77, 4.9, 6.3])
    m = synth.modal(base * ratios, np.array([1, 0.8, 0.75, 0.5, 0.4, 0.25, 0.15]), np.array([0.13, 0.1, 0.08, 0.065, 0.05, 0.04, 0.03]) * (1.2 if heavy else 0.8), 0.5)
    ground = synth.modal([172, 241, 333], [1.0, 0.6, 0.3], [0.16, 0.11, 0.08], 0.5) * (0.9 if heavy else 0.35)
    click = highpass(rng.standard_normal(n(0.5)).astype(np.float32), 1800) * np.exp(-tt(0.5) / 0.0016)
    grit = highpass(rng.standard_normal(n(0.5)).astype(np.float32), 3000) * np.exp(-tt(0.5) / 0.03) * 0.05
    x = m * 0.35 + ground * 0.5 + click * 0.55 + grit
    real = events(389692, 0.3)[0 if heavy else 2]
    add(x, highpass(real, 1200), 0, 0.35)
    return (x * (1.0 if heavy else 0.5)).astype(np.float32)


@sound("stone_knock_heavy", 1, pitch=0.0, reach=80.0, size=7.0)
def _(i, rng):
    x = np.pad(knock("heavy"), (0, n(1.2)))
    return x + space.reverb(x, "hollow", tail=False).mean(axis=1) * db(-13)


@sound("stone_knock_light", 1, pitch=0.0, reach=80.0, size=7.0)
def _(i, rng):
    x = np.pad(knock("light"), (0, n(1.0)))
    return x + space.reverb(x, "hollow", tail=False).mean(axis=1) * db(-13)


@sound("stone_word", 1, tail=0.8, pitch=0.0, reach=90.0, size=8.0, caption="caption.her_stone")
def _(i, rng):
    """Chapter five: she asks, with the stone in her hand."""
    x = figure(knock("heavy"), knock("light"), seconds=5)
    return x + space.reverb(x, "hollow", tail=False).mean(axis=1) * db(-13)


@sound("stone_word_far", 1, tail=1.2, pitch=0.0, reach=900.0, size=160.0, bus="Voice", caption="caption.stone_on_road")
def _(i, rng):
    """The Last Road: the same stone, the same hand, on metal, inside the light, impossibly far away."""
    x = figure(knock("heavy"), knock("light"), seconds=5)
    ring = figure(synth.modal([523, 1391, 2718, 4490], [1, 0.6, 0.3, 0.15], [1.6, 1.1, 0.6, 0.35], 2.0), synth.modal([740, 1967, 3840], [0.5, 0.3, 0.15], [0.9, 0.6, 0.3], 1.2), seconds=5)
    dry = x + ring * 0.035
    far = space.reverb(dry, "aether").mean(axis=1)[: n(9)]
    near = np.pad(lowpass(dry, 5200, 1), (0, n(9) - len(dry)))
    return near * 0.55 + far * 0.5


@sound("stone_word_true", 1, tail=0.8, pitch=0.0, reach=60.0, size=6.0, db=-4.0)
def _(i, rng):
    """The end of the credits, if wanted: close by, on the wood of a gate."""
    wood = figure(synth.modal([210, 395, 640, 1120], [1, 0.7, 0.4, 0.2], [0.12, 0.09, 0.06, 0.04], 0.4), synth.modal([290, 540, 880], [0.5, 0.35, 0.2], [0.08, 0.06, 0.04], 0.3), seconds=4)
    return figure(lowpass(knock("heavy"), 2600), lowpass(knock("light"), 2600), seconds=4) * 0.6 + wood * 0.5
