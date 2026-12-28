"""Boots, armour, breath, stones."""

from __future__ import annotations

import math

import numpy as np

from lib import space, synth
from lib.core import SR, add, bandpass, curve, db, env_ad, fade, follow, highpass, lowpass, n, tt

from . import sound
from .sources import pick


def thump(hz, decay, seconds=0.3, drop=0.6):
    t = tt(seconds)
    return (np.sin(2 * math.pi * np.cumsum(hz * (1 + drop * np.exp(-t / 0.012))) / SR) * np.exp(-t / decay)).astype(np.float32)


def crumbs(rng, seconds, rate, lo, hi, decay, power=1.0):
    """Many tiny collisions, fewer and fewer: the sound of loose stuff settling."""
    m = n(seconds)
    t = np.arange(m) / SR
    hits = (rng.random(m) < rate / SR * np.exp(-t / decay)) * rng.normal(0, 1, m) * np.exp(-t / decay) ** power
    ring = np.exp(-tt(0.004) / 0.0009) * np.sin(2 * math.pi * rng.uniform(lo, hi) * tt(0.004))
    x = np.convolve(hits, ring)[:m]
    return bandpass(x.astype(np.float32), lo, hi, 1)


def boot(rng, weight=1.0, hz=70):
    """The man in it: heel, then toe, a little apart."""
    x = np.zeros(n(0.5), np.float32)
    add(x, thump(hz * rng.uniform(0.92, 1.08), 0.045), 0, 0.8 * weight)
    add(x, thump(hz * 1.25 * rng.uniform(0.92, 1.08), 0.03), n(rng.uniform(0.085, 0.12)), 0.35 * weight)
    return x


def armour(rng, amount=1.0):
    """Plates and buckles, very small. It is well made and does not clatter."""
    x = np.zeros(n(0.4), np.float32)
    for _ in range(rng.integers(1, 4)):
        f = rng.uniform(1900, 3600)
        k = synth.modal(f * np.array([1, 1.47, 2.09, 2.83]), rng.uniform(0.2, 1, 4), rng.uniform(0.03, 0.11, 4), 0.15)
        add(x, k, n(rng.uniform(0, 0.16)), rng.uniform(0.02, 0.07) * amount)
    return x


STEP = dict(pitch=0.07, reach=22.0, size=3.0)


def _step(rng, real, i, seconds, gain, lo, body, hz=70, plates=1.0, soft=None):
    x = np.zeros(n(0.55), np.float32)
    y = pick(real, i, seconds)
    if soft:
        y = lowpass(y, soft, 1)
    # The ground speaks first; the weight of the man is only just there.
    y = highpass(y, lo, 1)
    add(x, y / (np.abs(y).max() + 1e-9), 0, gain)
    add(x, boot(rng, body * 0.45, hz), 0)
    add(x, armour(rng, plates), n(0.01))
    return x


@sound("step_ash", 7, db=-15.0, **STEP)
def _(i, rng):
    x = _step(rng, (431893, 420552, 335181), i, 0.36, 0.42, 160, 0.42, 62, soft=3200)
    add(x, crumbs(rng, 0.35, 900, 700, 3800, 0.09), n(0.015), 0.5)
    return x


@sound("step_moss", 6, db=-17.0, **STEP)
def _(i, rng):
    return _step(rng, (411148, 422745), i, 0.3, 0.3, 140, 0.45, 58, 0.8, soft=1800)


@sound("step_grass", 6, db=-15.0, **STEP)
def _(i, rng):
    return _step(rng, (411148, 422745, 422739), i, 0.36, 0.55, 260, 0.35, 64, 0.4)


@sound("step_rock", 7, db=-12.0, **STEP)
def _(i, rng):
    x = _step(rng, (422756, 422762, 431902, 219673), i, 0.3, 0.6, 90, 0.5, 78)
    add(x, crumbs(rng, 0.2, 260, 1500, 6000, 0.05), n(0.02), 0.25)
    return x


@sound("step_gravel", 7, db=-12.0, **STEP)
def _(i, rng):
    x = _step(rng, (398778, 422758, 422747, 419931), i, 0.4, 0.6, 180, 0.4, 70)
    add(x, crumbs(rng, 0.4, 420, 1200, 5200, 0.11), n(0.02), 0.4)
    return x


@sound("step_metal", 7, db=-12.0, **{**STEP, "reach": 32.0})
def _(i, rng):
    x = _step(rng, (421134, 422687, 421147), i, 0.4, 0.6, 80, 0.4, 84)
    plate = synth.modal(np.array([188, 301, 446, 733, 1160]) * rng.uniform(0.96, 1.04), [1, 0.8, 0.6, 0.35, 0.2], [0.22, 0.17, 0.13, 0.09, 0.06], 0.4)
    add(x, plate, 0, 0.16)
    return x


@sound("step_water", 6, db=-12.0, **STEP)
def _(i, rng):
    return _step(rng, (249911, 236293), i, 0.5, 0.7, 200, 0.25, 74)


@sound("step_shells", 6, db=-13.0, **STEP)
def _(i, rng):
    """The sea that left. Thin, dry, many small breakings."""
    x = _step(rng, (398764, 355052, 398768), i, 0.34, 0.45, 500, 0.35, 66)
    add(x, crumbs(rng, 0.45, 700, 2600, 9000, 0.1), n(0.01), 0.6)
    return x


@sound("armour_move", 6, db=-22.0, reach=12.0, size=2.0)
def _(i, rng):
    x = np.zeros(n(0.7), np.float32)
    for _ in range(3):
        add(x, armour(rng, 2.0), n(rng.uniform(0, 0.25)))
    add(x, lowpass(pick((426815, 398897), i, 0.5), 2600), n(0.03), 0.25)
    return x


@sound("cloak", 5, db=-22.0, reach=12.0, size=2.0)
def _(i, rng):
    s = np.exp(-(((tt(0.6) - 0.22) / 0.11) ** 2)).astype(np.float32)
    folds = 0.5 + 0.5 * lowpass(rng.standard_normal(n(0.6)).astype(np.float32), 30) * 8
    return bandpass(rng.standard_normal(n(0.6)).astype(np.float32), 180, 2400) * s * folds


@sound("dodge", 4, db=-11.0, reach=22.0, size=3.0)
def _(i, rng):
    x = np.zeros(n(0.95), np.float32)
    t = tt(0.4)
    air = bandpass(rng.standard_normal(len(t)).astype(np.float32), 200, 1500) * np.exp(-(((t - 0.14) / 0.07) ** 2)).astype(np.float32)
    add(x, air, 0, 0.8)
    add(x, thump(66, 0.07), n(0.24), 0.9)
    add(x, lowpass(pick((335181, 431893), i, 0.4), 2600), n(0.25), 0.5)
    for k in (0.05, 0.27, 0.5):
        add(x, armour(rng, 2.2), n(k))
    return x


@sound("land", 4, db=-8.0, reach=30.0, size=4.0)
def _(i, rng):
    x = np.zeros(n(0.7), np.float32)
    add(x, thump(54, 0.1), 0, 1.0)
    add(x, thump(71, 0.06), n(0.07), 0.6)
    add(x, lowpass(pick((335181, 398778), i, 0.4), 3500), 0, 0.5)
    add(x, armour(rng, 3.0), n(0.02))
    return x


@sound("throw", 4, db=-15.0, reach=15.0, size=2.5)
def _(i, rng):
    s = 0.42
    x = synth.sweep_filter(rng.standard_normal(n(s)).astype(np.float32), curve([(0, 500), (0.2, 1500), (s, 700)], n(s)), 1.4)
    x *= np.exp(-(((tt(s) - 0.17) / 0.06) ** 2)).astype(np.float32)
    add(x, armour(rng, 2.0), 0)
    return x


# --- the man himself --------------------------------------------------------------


def _mouth(rng, seconds, f1, f2, colour=1.0):
    x = synth.noise(seconds, seed=int(rng.integers(1 << 30)), color=-0.6)
    return 0.8 * bandpass(x, f1 * 0.75, f1 * 1.35, 1) + 0.6 * bandpass(x, f2 * 0.8, f2 * 1.25, 1) + 0.16 * highpass(x, 3200, 1) * colour


def breaths(rng, seconds, every, deep, rough):
    """A seamless loop of breathing, made to order: in through the nose, out through the mouth."""
    x = np.zeros(n(seconds), np.float32)
    count = int(round(seconds / every))
    for k in range(count):
        t0 = k * seconds / count
        a, b = every * 0.36, every * 0.5
        i_ = _mouth(rng, a, 900, 2600, 1.6) * np.sin(np.linspace(0, math.pi, n(a))).astype(np.float32) ** 1.4
        o_ = _mouth(rng, b, 560, 1450, 0.7) * (np.linspace(0, 1, n(b)) ** 0.35 * np.linspace(1, 0, n(b)) ** 1.5).astype(np.float32) * 1.7
        if rough:
            o_ *= 1 + rough * lowpass(rng.standard_normal(len(o_)).astype(np.float32), 38, 2) * 6
        for y, at, g in ((i_, t0 + 0.02, 0.62), (o_, t0 + every * 0.43, 1.0)):
            y = y * g * rng.uniform(0.85, 1.1) * deep
            at = n(at)
            m = min(len(y), len(x) - at)
            x[at : at + m] += y[:m]
            if m < len(y):
                x[: len(y) - m] += y[m:]
    return x


@sound("breath_easy", 1, loop=True, peak=-9.0, db=-24.0, pitch=0.0, reach=8.0, size=1.5)
def _(i, rng):
    return breaths(rng, 21.0, 4.2, 0.7, 0.0)


@sound("breath_hard", 1, loop=True, peak=-6.0, db=-15.0, pitch=0.0, reach=14.0, size=2.0)
def _(i, rng):
    x = breaths(rng, 15.6, 1.56, 1.0, 0.35)
    # A little voice in it, at the back of the throat.
    t = tt(15.6)
    voice = np.sin(2 * math.pi * 104 * t + 2 * np.sin(2 * math.pi * 208 * t)).astype(np.float32)
    return x + lowpass(voice, 900) * follow(x, 60).astype(np.float32) * 0.10


@sound("heart", 1, loop=True, peak=-4.0, db=-12.0, pitch=0.0, reach=8.0, size=2.0)
def _(i, rng):
    x = np.zeros(n(8.8), np.float32)
    for k in range(10):
        add(x, lowpass(thump(47, 0.075, 0.4, 0.5), 160), n(k * 0.88 + 0.02), rng.uniform(0.9, 1.0))
        add(x, lowpass(thump(58, 0.05, 0.3, 0.4), 200), n(k * 0.88 + 0.30), 0.55 * rng.uniform(0.9, 1.0))
    return x


@sound("heart_far", 1, loop=True, peak=-8.0, db=-16.0, pitch=0.0, reach=30.0, size=6.0, bus="Voice", caption="caption.heart")
def _(i, rng):
    """Hers, listened for. 'It was a long way off.' Too slow."""
    x = np.zeros(n(14.4), np.float32)
    for k in range(6):
        add(x, lowpass(thump(44, 0.09, 0.5, 0.4), 120), n(k * 2.4 + 0.05), rng.uniform(0.8, 1.0))
        add(x, lowpass(thump(52, 0.06, 0.4, 0.3), 140), n(k * 2.4 + 0.47), 0.45)
    y = space.reverb(np.concatenate([x, x]), "hall", tail=False).mean(axis=1)[len(x) :]
    return x * 0.6 + y * 0.7


@sound("hurt", 4, db=-7.0, pitch=0.04, reach=25.0, size=4.0)
def _(i, rng):
    x = np.zeros(n(0.7), np.float32)
    add(x, thump(86, 0.08), 0, 0.9)
    add(x, synth.modal([410, 890, 1520, 2650], [1, 0.7, 0.5, 0.3], [0.25, 0.18, 0.12, 0.08], 0.4, seed=i), 0, 0.22)
    out = _mouth(rng, 0.3, 620, 1300, 0.6) * env_ad(n(0.3), 0.012, 0.28)
    t = tt(0.3)
    f = 128 * (1 - 0.35 * t / 0.3)
    voice = sum(np.sin(2 * math.pi * np.cumsum(f * k) / SR) / k for k in range(1, 12)).astype(np.float32)
    voice = 0.8 * bandpass(voice, 450, 800, 1) + 0.5 * bandpass(voice, 1000, 1500, 1)
    add(x, out * 1.2 + voice * env_ad(n(0.3), 0.02, 0.24) * 0.5, n(0.045), 0.8)
    return x


# --- stones: he reads the ground by them, so each surface must be unmistakable -----------

STONE = dict(pitch=0.05, reach=110.0, size=14.0)


def bounces(rng, first, count, gap, fall, make):
    """A thrown stone: it lands, and then has second thoughts."""
    x = np.zeros(n(2.6), np.float32)
    t, g = 0.0, first
    for k in range(count):
        add(x, make(k), n(t), g)
        t += gap * rng.uniform(0.8, 1.2)
        gap *= 0.62
        g *= fall
    return x


def clack(rng, base, bright=1.0):
    r = np.array([1, 1.58, 2.31, 3.02, 4.1, 5.4])
    x = synth.modal(base * r * rng.uniform(0.95, 1.05), np.array([1, 0.8, 0.7, 0.5, 0.35, 0.2]) * bright ** np.arange(6), np.array([0.1, 0.08, 0.065, 0.05, 0.04, 0.03]), 0.35)
    click = highpass(rng.standard_normal(n(0.35)).astype(np.float32), 1500) * np.exp(-tt(0.35) / 0.002)
    return x * 0.5 + click * 0.5


def echo(x, room="gorge", wet=-12, seconds=4.0):
    x = np.pad(x, (0, max(0, n(seconds) - len(x))))
    return x + space.reverb(x, room, tail=False).mean(axis=1) * db(wet)


@sound("stone_rock", 5, tail=0.8, caption="caption.stone_lands", **STONE)
def _(i, rng):
    x = bounces(rng, 1.0, 4, 0.24, 0.5, lambda k: clack(rng, 760 + 60 * i + 130 * k))
    add(x, thump(140, 0.03), 0, 0.5)
    return echo(x)


@sound("stone_gravel", 5, tail=0.8, db=-1.0, caption="caption.stone_lands", **STONE)
def _(i, rng):
    x = bounces(rng, 0.8, 5, 0.16, 0.62, lambda k: clack(rng, 1150 + 120 * k, 0.8))
    add(x, crumbs(rng, 2.0, 340, 900, 5200, 0.55), n(0.03), 1.1)
    add(x, pick((398778, 419931), i, 0.4), 0, 0.5)
    return echo(x, wet=-15)


@sound("stone_ash", 4, tail=0.4, db=-5.0, caption="caption.stone_lands", **STONE)
def _(i, rng):
    """Almost swallowed: a soft blow and a sigh of dust."""
    x = np.zeros(n(1.2), np.float32)
    add(x, thump(88, 0.05), 0, 1.0)
    add(x, lowpass(pick((335181, 431893), i, 0.4), 1800), 0, 0.55)
    add(x, crumbs(rng, 0.8, 1300, 600, 2600, 0.18), n(0.02), 0.45)
    return echo(x, wet=-20, seconds=2.4)


@sound("stone_moss", 4, tail=0.3, db=-7.0, caption="caption.stone_lands", **STONE)
def _(i, rng):
    x = np.zeros(n(0.9), np.float32)
    add(x, thump(74, 0.06), 0, 1.0)
    add(x, lowpass(pick((411148, 422745), i, 0.3), 1300), 0, 0.35)
    return echo(x, wet=-22, seconds=2.0)


@sound("stone_grass", 3, tail=0.3, db=-8.0, **STONE)
def _(i, rng):
    x = np.zeros(n(0.6), np.float32)
    add(x, thump(80, 0.05), 0, 0.9)
    add(x, pick((411148, 422745), i, 0.35), 0, 0.5)
    return x


@sound("stone_metal", 4, tail=1.0, caption="caption.stone_lands", **STONE)
def _(i, rng):
    def ring(k):
        m = synth.modal(np.array([372, 711, 1190, 1874, 2912, 4210]) * (1 + 0.03 * i), [1, 0.9, 0.7, 0.5, 0.35, 0.2],
                        np.array([1.5, 1.2, 0.9, 0.6, 0.4, 0.25]) * (0.9**k), 1.9, seed=k) * 0.4
        add(m, clack(rng, 1300), 0, 0.4)
        return m

    return echo(bounces(rng, 1.0, 4, 0.3, 0.5, ring), "hollow", -11)


@sound("stone_water", 5, tail=0.8, db=-2.0, caption="caption.stone_lands", **STONE)
def _(i, rng):
    x = np.zeros(n(2.2), np.float32)
    add(x, pick((236293, 249911), i, 0.5), 0, 0.5)
    # The hole in the water closing: a rising bubble, and two small ones after it.
    for at, f, g in ((0.05, 310, 1.0), (0.2, 520, 0.5), (0.33, 690, 0.3)):
        t = tt(0.16)
        b = np.sin(2 * math.pi * np.cumsum(f * rng.uniform(0.9, 1.1) * (1 + 1.1 * t / 0.16)) / SR) * np.exp(-t / 0.045) * np.clip(t / 0.004, 0, 1)
        add(x, b.astype(np.float32), n(at), g)
    for _ in range(9):
        t = tt(0.05)
        add(x, (np.sin(2 * math.pi * rng.uniform(1200, 3000) * t * (1 + 4 * t)) * np.exp(-t / 0.01)).astype(np.float32), n(rng.uniform(0.3, 1.3)), rng.uniform(0.02, 0.12))
    return echo(x)


@sound("stone_lost", 3, tail=1.0, db=-9.0, pitch=0.03, reach=110.0, size=14.0, caption="caption.stone_lost")
def _(i, rng):
    """It does not land. A breath of cold air comes up instead, and is polite about it."""
    s = 4.2
    x = synth.sweep_filter(synth.noise(s, seed=i, color=-1.0), curve([(0, 240), (1.6, 520), (s, 170)], n(s)), 5) * curve([(0, 0), (1.5, 1), (s, 0)], n(s)) ** 1.5
    # One touch on the wall, a very long way down.
    y = np.zeros(n(s), np.float32)
    add(y, lowpass(clack(rng, 700), 900), n(2.1 + 0.2 * i), 0.10)
    return x * 0.5 + space.reverb(y, "vast", tail=False).mean(axis=1)


@sound("stone_flesh", 4, db=-6.0, reach=40.0, size=6.0)
def _(i, rng):
    x = np.zeros(n(0.4), np.float32)
    add(x, thump(105, 0.05), 0, 1.0)
    add(x, bandpass(rng.standard_normal(n(0.12)).astype(np.float32), 200, 1400) * env_ad(n(0.12), 0.001, 0.09), 0, 1.0)
    return x


@sound("stone_pick_up", 3, db=-19.0, reach=8.0, size=2.0)
def _(i, rng):
    x = np.zeros(n(0.4), np.float32)
    add(x, lowpass(pick((398778,), i, 0.25), 4000), 0, 0.5)
    add(x, clack(rng, 1500, 0.7), n(0.09), 0.12)
    return x


@sound("rim_crumbles", 4, tail=1.0, db=-5.0, reach=30.0, size=5.0)
def _(i, rng):
    """The edge under his boot, going."""
    x = np.zeros(n(3.0), np.float32)
    add(x, pick((419931, 398778), i, 0.45), 0, 0.8)
    add(x, crumbs(rng, 1.4, 500, 700, 4200, 0.4), 0, 1.0)
    for k in range(5):
        add(x, lowpass(clack(rng, 700 + 150 * k), 2600 / (1 + 0.5 * k)), n(0.35 + 0.33 * k * rng.uniform(0.8, 1.2)), 0.35 * 0.6**k)
    return echo(x, wet=-9, seconds=5)


@sound("wreck", 5, tail=0.6, db=-10.0, reach=35.0, size=5.0)
def _(i, rng):
    """Chapter five: something small and human, underfoot."""
    x = np.zeros(n(1.2), np.float32)
    add(x, pick((386213, 386218, 392070), i, 0.7), 0, 0.5)
    add(x, crumbs(rng, 0.7, 200, 1800, 7000, 0.16), n(0.02), 0.6)
    return echo(x, "hollow", -11, 3.0)
