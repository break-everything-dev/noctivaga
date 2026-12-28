"""Ambience: the sound of each country when nothing is happening. Stereo, seamless, quiet."""

from __future__ import annotations

import math

import numpy as np

from lib import space, synth
from lib.core import SR, add, bandpass, curve, db, fade, highpass, lowpass, n, seeded, tt

from . import bed
from .beasts import slow, unit
from .foley import clack, crumbs, thump
from .places import flame
from .sources import clip, pick, repitch

FOLD = 5.0


def wind(rng, seconds, low, high, gust=0.12, q=1.6, color=-1.0, depth=0.7, seed=0):
    """Two decorrelated ears of filtered noise whose pitch and strength wander together, as weather does."""
    m = n(seconds)
    g = 0.5 + 0.5 * synth.wander(m, gust, rng)
    fine = 0.5 + 0.5 * synth.wander(m, gust * 6, rng)
    e = (1 - depth) + depth * (0.75 * g + 0.25 * fine)
    hz = low * (high / low) ** (0.8 * g + 0.2 * fine)
    x = synth.noise(seconds, seed=f"{seed}{int(rng.integers(1 << 30))}", color=color, ch=2)
    return synth.sweep_filter(x, hz, q) * (e**1.6)[:, None]


def whistle(rng, seconds, notes, gust=0.09, level=0.1):
    """Wind finding an edge: narrow, only at the top of a gust."""
    m = n(seconds)
    out = np.zeros((m, 2), np.float32)
    for k, f in enumerate(notes):
        e = np.clip(synth.wander(m, gust, rng) - 0.25, 0, 1) ** 1.5
        hz = f * (1 + 0.03 * synth.wander(m, 0.5, rng))
        x = synth.sweep_filter(rng.standard_normal(m).astype(np.float32), hz, 45) * e
        p = rng.uniform(-0.8, 0.8)
        out += np.stack([x * (1 - max(0, p)), x * (1 + min(0, p))], 1)
    return out * level


def scatter(out, rng, sounds, every, gain=(-18, -6), room="vast", wet=-3, margin=8.0):
    """Lay far events over a bed, in random places, never on the seam."""
    m = len(out)
    layer = np.zeros_like(out)
    t = rng.uniform(2, every)
    while t < m / SR - margin - FOLD:
        x = sounds[int(rng.integers(len(sounds)))]
        p = (rng.uniform(-0.9, 0.9) + 1) * math.pi / 4
        add(layer, np.stack([x * math.cos(p), x * math.sin(p)], 1).astype(np.float32), n(t), db(rng.uniform(*gain)))
        t += every * rng.uniform(0.5, 1.5)
    if room:
        layer = layer * 0.4 + space.reverb(layer, room, tail=False) * db(wet)
    return out + layer


def loop(x):
    return synth.seamless(x, FOLD)


@bed("meadow", 60, -30)
def _(s, rng):
    """'Nobody ever asked me what the sun sounded like. It sounded like bees.'"""
    x = wind(rng, s + FOLD, 900, 3400, 0.16, 0.9, -0.4, 0.6) * 0.5  # grass
    for id, g, rate in ((201613, 0.16, 1.0), (345793, 0.05, 0.9)):
        b = clip(id, 0.8)
        b = np.tile(synth.seamless(b, 1.0), 12)[: len(x)]
        drift = 0.5 + 0.5 * synth.wander(len(x), 0.1, rng)
        x += np.stack([b * drift, b * (1 - drift)], 1) * g
    lark = unit(highpass(clip(244357, 1.6), 1800))
    x = scatter(x, rng, [lark[n(k) : n(k + 5)] * np.hanning(n(5)).astype(np.float32) for k in (0, 5, 10, 15)], 9, (-26, -16), "meadow", -12)
    return loop(x)


@bed("tower", 60, -34)
def _(s, rng):
    m = n(s + FOLD)
    t = np.arange(m) / SR
    hum = np.zeros((m, 2), np.float32)
    for f, g in ((55, 1.0), (110, 0.5), (165, 0.2), (220.5, 0.12), (329, 0.05)):
        for c in (0, 1):
            hum[:, c] += (np.sin(2 * math.pi * (f + 0.07 * c) * t + c) * g).astype(np.float32)
    air = wind(rng, s + FOLD, 200, 520, 0.08, 0.8, -1.2, 0.3)
    return loop(hum * 0.09 * (0.8 + 0.2 * synth.wander(m, 0.2, rng))[:, None] + air)


@bed("gate_hall", 50, -36)
def _(s, rng):
    """Two thousand men, keeping silent."""
    x = wind(rng, s + FOLD, 90, 240, 0.07, 0.8, -1.4, 0.4) * 1.4
    from .foley import armour

    bits = [np.concatenate([armour(rng, 3.0), np.zeros(n(0.3), np.float32)]) for _ in range(8)]
    bits += [lowpass(pick((422756,), 0, 0.3), 900) * 0.5]
    return loop(scatter(x, rng, bits, 2.6, (-24, -12), "vast", 0))


@bed("dunes", 90, -30)
def _(s, rng):
    """Wind over ash. Everything in it is a long way off."""
    x = wind(rng, s + FOLD, 150, 620, 0.09, 1.3, -1.1) + wind(rng, s + FOLD, 1400, 3600, 0.13, 0.9, -0.3, 0.9) * 0.10
    x += whistle(rng, s + FOLD, (392, 587), level=0.10)
    from .beasts import _howl

    far = [lowpass(_howl(k, rng), 500, 1) for k in range(3)] + [lowpass(thump(31, 0.4, 1.5, 0.8), 90) * 2]
    return loop(scatter(x, rng, far, 24, (-30, -20), "vast", 2, 12))


@bed("road", 60, -34)
def _(s, rng):
    """Beside the Road Where the Silent Ones Walk: the wind goes round it."""
    x = wind(rng, s + FOLD, 110, 330, 0.06, 1.2, -1.4, 0.5)
    return loop(x + whistle(rng, s + FOLD, (220,), 0.05, 0.05))


@bed("watcher", 70, -32)
def _(s, rng):
    """Beneath the Watcher. Low, slow, and there may be a pulse in it."""
    m = n(s + FOLD)
    x = wind(rng, s + FOLD, 60, 190, 0.05, 1.1, -1.6, 0.5) * 1.6
    beat = np.zeros(m, np.float32)
    k = 0.4
    while k < s + FOLD - 2:
        add(beat, lowpass(thump(24, 0.6, 2.2, 0.3), 60), n(k), 1.0)
        k += 7.2
    return loop(x + np.stack([beat, beat], 1) * 0.35 + whistle(rng, s + FOLD, (174.6,), 0.05, 0.06))


@bed("house_country", 70, -33)
def _(s, rng):
    x = wind(rng, s + FOLD, 180, 480, 0.07, 1.2, -1.2, 0.5)
    m = len(x)
    t = np.arange(m) / SR
    # A warm lit chord, so faint that you might be making it up: C, E, G.
    glow = sum(np.sin(2 * math.pi * f * t + k) * (0.5 + 0.5 * synth.wander(m, 0.08, rng)) for k, f in enumerate((261.6, 329.6, 392.0, 523.2)))
    return loop(x + np.stack([glow, np.roll(glow, n(0.013))], 1).astype(np.float32) * 0.006)


@bed("slope_wind", 80, -36)
def _(s, rng):
    """No light at all. The air is falling, like the ground."""
    x = wind(rng, s + FOLD, 45, 170, 0.05, 1.0, -1.7, 0.6) * 1.6 + wind(rng, s + FOLD, 300, 700, 0.06, 2.5, -1.0, 0.95) * 0.12
    return loop(x + whistle(rng, s + FOLD, (146.8,), 0.04, 0.05))


@bed("gorge", 72, -30)
def _(s, rng):
    m = n(s + FOLD)
    x = wind(rng, s + FOLD, 70, 260, 0.07, 1.0, -1.4, 0.5) * 1.3
    f = np.stack([flame(rng, s + FOLD, 1.6, 2)[:m], flame(rng, s + FOLD, 1.6, 2)[:m]], 1) * 0.35
    x += f * (0.5 + 0.5 * synth.wander(m, 0.2, rng))[:, None]
    stones = [np.concatenate([lowpass(clack(rng, 700 + 120 * k), 1800), np.zeros(n(0.5), np.float32)]) for k in range(5)]
    return loop(scatter(x, rng, stones, 9, (-24, -10), "gorge", 0))


@bed("dry_sea", 70, -30)
def _(s, rng):
    """The shore. It breathes in and out like something that remembers how."""
    m = n(s + FOLD)
    x = wind(rng, s + FOLD, 160, 520, 0.09, 1.1, -1.0, 0.5) * 0.7
    surf = synth.noise(s + FOLD, seed="surf", color=-0.9, ch=2)
    swell = (0.5 - 0.5 * np.cos(2 * math.pi * np.arange(m) / SR / 10.0)) ** 2.2
    x += synth.sweep_filter(surf, 250 + 900 * swell, 0.8) * (0.08 + swell)[:, None] * 0.55
    bits = [crumbs(rng, 0.5, 300, 2600, 8000, 0.15) for _ in range(5)]
    return loop(scatter(x, rng, bits, 5, (-22, -12), "vast", -8))


@bed("lesser", 80, -33)
def _(s, rng):
    """A mile of dark rooms. Water, somewhere. Metal, cooling, that has been cooling for weeks."""
    x = wind(rng, s + FOLD, 80, 230, 0.06, 1.8, -1.4, 0.5) * 1.2
    from . import SOUNDS

    drips = [SOUNDS["drip"]["make"](k, rng) for k in range(4)]
    tick = [np.concatenate([highpass(clack(rng, 900 + 200 * k), 500), np.zeros(n(0.2), np.float32)]) for k in range(3)]
    groan = [unit(slow(399453, 0.25, 0.2, 1.4)) * np.hanning(len(slow(399453, 0.25, 0.2, 1.4))).astype(np.float32)]
    x = scatter(x, rng, drips, 3.2, (-24, -10), "hollow", -4)
    x = scatter(x, rng, tick, 11, (-26, -14), "hollow", 0)
    return loop(scatter(x, rng, groan, 23, (-26, -18), "hollow", 2, 10) + whistle(rng, s + FOLD, (233.1, 311.1), 0.06, 0.05))


@bed("night_awake", 70, -27)
def _(s, rng):
    """Chapter seven. The whole Land has got up."""
    x = wind(rng, s + FOLD, 130, 800, 0.16, 1.2, -1.1) * 1.2 + whistle(rng, s + FOLD, (293.7, 440, 587.3), 0.14, 0.09)
    from .beasts import _howl

    far = [lowpass(_howl(k, rng), 900, 1) for k in range(4)] + [lowpass(thump(30, 0.4, 1.6, 0.9), 120) * 2.5]
    far += [lowpass(unit(slow(399326, 0.7, 2 + 3 * k, 5 + 3 * k)), 300) for k in range(2)]
    return loop(scatter(x, rng, far, 6.5, (-24, -11), "vast", 0, 11))


@bed("last_road", 80, -36)
def _(s, rng):
    """'The only quiet that I have ever trusted.' The luminous breath of the Earth-Current, and room."""
    m = n(s + FOLD)
    x = wind(rng, s + FOLD, 200, 620, 0.05, 0.7, -1.2, 0.35) * 0.7
    t = np.arange(m) / SR
    for f, g in ((110, 1.0), (164.8, 0.6), (220, 0.5), (329.6, 0.25), (440, 0.15)):
        for c in (0, 1):
            x[:, c] += (np.sin(2 * math.pi * (f + 0.05 * c) * t + 1.3 * c) * g * (0.5 + 0.5 * synth.wander(m, 0.07, rng))).astype(np.float32) * 0.02
    return loop(x)


@bed("fields", 60, -30)
def _(s, rng):
    """Made light, real grass. Much like the meadow; the birds are not sure yet."""
    x = wind(rng, s + FOLD, 800, 2900, 0.12, 0.9, -0.4, 0.5) * 0.45
    b = np.tile(synth.seamless(clip(201613, 0.8), 1.0), 12)[: len(x)]
    d = 0.5 + 0.5 * synth.wander(len(x), 0.09, rng)
    x += np.stack([b * d, b * (1 - d)], 1) * 0.10
    m = len(x)
    x += (np.sin(2 * math.pi * 110 * np.arange(m) / SR) * 0.004).astype(np.float32)[:, None]
    lark = unit(highpass(clip(244357, 1.6), 1800))
    return loop(scatter(x, rng, [lark[n(k) : n(k + 2.2)] * np.hanning(n(2.2)).astype(np.float32) for k in (1, 6, 12)], 13, (-28, -18), "meadow", -10))
