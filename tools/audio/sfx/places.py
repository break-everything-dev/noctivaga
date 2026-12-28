"""Fire, gates, engines, the Fountain, old weapons."""

from __future__ import annotations

import math

import numpy as np

from lib import space, synth
from lib.core import SR, add, bandpass, curve, db, env_ad, fade, highpass, lowpass, n, saturate, seeded, tt
from lib.sampler import hit

from . import sound
from .beasts import slow, unit
from .foley import clack, crumbs, echo, thump
from .sources import clip, events, pick, repitch


def flame(rng, seconds, size=1.0, crackle=20):
    """Fire in a hole: a soft body that flutters, and small dry remarks."""
    m = n(seconds)
    flutter = 0.55 + 0.45 * lowpass(rng.standard_normal(m).astype(np.float32), 7 / size) * 28
    body = lowpass(synth.noise(seconds, seed=int(rng.integers(1 << 30)), color=-1.3), 480 / size) * np.clip(flutter, 0.1, 1.6) * 2.2
    hiss = bandpass(rng.standard_normal(m).astype(np.float32), 1500, 6500) * 0.02 * np.clip(flutter, 0, 1.5)
    x = body + hiss
    for _ in range(int(seconds * crackle)):
        f = rng.uniform(900, 4200)
        k = tt(0.03)
        add(x, (np.sin(2 * math.pi * f * k) * np.exp(-k / rng.uniform(0.001, 0.006))).astype(np.float32), int(rng.integers(0, m)), 0.5 * rng.pareto(2.2) * 0.18)
    return x


@sound("fire_hole", 1, loop=True, db=-9.0, pitch=0.0, reach=32.0, size=4.0, caption="caption.fire_mutters")
def _(i, rng):
    """It has been muttering to itself for a million years."""
    x = flame(rng, 25.5, 1.0, 9)
    # The muttering: something almost like syllables, far down.
    m = len(x)
    syll = np.clip(lowpass(rng.standard_normal(m).astype(np.float32), 3.1) * 45, 0, 1)
    ph = 2 * math.pi * np.cumsum(62 + 9 * lowpass(rng.standard_normal(m).astype(np.float32), 2) * 50) / SR
    v = np.zeros(m, np.float32)
    src = (2 * ((ph / 6.2832) % 1) - 1).astype(np.float32)
    for f, g in ((310, 1), (690, 0.6)):
        v += bandpass(src, f * 0.85, f * 1.15, 1) * g
    return synth.seamless(x + v * syll * 0.12, 1.5)


@sound("fire_sit", 1, tail=0.4, db=-14.0, reach=10.0, size=2.0)
def _(i, rng):
    from .foley import armour

    x = np.zeros(n(1.6), np.float32)
    for k in (0.0, 0.25, 0.7):
        add(x, armour(rng, 2.5), n(k))
    add(x, thump(60, 0.08), n(0.55), 0.7)
    add(x, lowpass(pick((335181,), 0, 0.4), 1500), n(0.55), 0.4)
    return x


@sound("scorch", 3, tail=0.3, db=-3.0, reach=40.0, size=6.0)
def _(i, rng):
    s = 1.0
    x = synth.sweep_filter(rng.standard_normal(n(s)).astype(np.float32), curve([(0, 700), (0.12, 2600), (s, 400)], n(s)), 1.1) * env_ad(n(s), 0.04, 0.9)
    return saturate(x + flame(rng, s, 0.7, 60) * env_ad(n(s), 0.02, 0.9), 6)


# --- the Great Gas Fountain: a monstrous organ ----------------------------------------------


def pipes(seconds, notes, breath, seed=0):
    """Flue pipes as wide as streets: each a tone that has to be blown up to pitch, wrapped in its own wind."""
    m = n(seconds)
    rng = seeded("pipes", seed)
    b = np.asarray(breath, np.float32)
    out = np.zeros(m, np.float32)
    air = rng.standard_normal(m).astype(np.float32)
    for f, g in notes:
        bend = 1 - 0.035 * (1 - np.clip(b, 0, 1)) + 0.0025 * np.sin(2 * math.pi * rng.uniform(3, 5) * np.arange(m) / SR)
        ph = 2 * math.pi * np.cumsum(f * bend) / SR
        tone = sum(np.sin(k * ph + rng.uniform(0, 6)) * a for k, a in ((1, 1.0), (2, 0.42), (3, 0.5), (4, 0.16), (5, 0.22), (6, 0.08), (8, 0.05)))
        chiff = bandpass(air, f * 1.8, f * 4.2, 1) * 0.5
        out += (tone.astype(np.float32) * b**1.5 + chiff * b * 0.6) * g
    return out


FLAME_NOTES = [(27.5, 0.7), (55, 1.0), (82.41, 0.8), (110, 0.7), (164.81, 0.5), (220, 0.4), (261.63, 0.28), (329.63, 0.24), (440, 0.12)]


@sound("fountain_intake", 2, db=4.0, tail=0.1, pitch=0.0, reach=600.0, size=70.0)
def _(i, rng):
    """1.3 s: the gorge breathes in. The small flames bow."""
    s = 1.45
    e = curve([(0, 0), (1.15, 1), (1.3, 0.35), (s, 0)], n(s), 0.03)
    x = synth.sweep_filter(synth.noise(s, seed=i, color=-0.8), curve([(0, 150), (1.2, 900), (s, 1400)], n(s)), 2.2) * e * 2
    sub = np.sin(2 * math.pi * np.cumsum(curve([(0, 22), (1.3, 41), (s, 44)], n(s))) / SR).astype(np.float32) * e
    return echo(x + sub * 0.5, "gorge", -11, 2.6)


@sound("fountain_leap", 3, peak=-1.0, db=9.0, tail=2.5, pitch=0.0, reach=900.0, size=110.0, caption="caption.fountain_rises")
def _(i, rng):
    """A flame hundreds of feet high, piping: up in 0.7 s, and it holds for the 7.5 s that it stands."""
    s = 10.6
    e = curve([(0, 0), (0.35, 0.5), (0.75, 1.0), (3.0, 0.92), (6.0, 0.97), (8.1, 0.9), (9.6, 0.25), (s, 0)], n(s), 0.12)
    shift = (1.0, 1.0595**-2, 1.0595**-4)[i]  # each leap speaks a little lower than the last
    organ = pipes(s, [(f * shift if f > 60 else f, g) for f, g in FLAME_NOTES], e * (0.93 + 0.07 * synth.wander(n(s), 2.2, rng)), i)
    roar = lowpass(synth.noise(s, seed=20 + i, color=-1.0), 1700) * e * (0.8 + 0.35 * synth.wander(n(s), 7, rng)) * 2.3
    x = organ * 0.32 + roar
    add(x, thump(30, 0.5, 2.0, 1.4), n(0.2), 1.0)
    add(x, unit(clip(386162)[: n(2.5)]), n(0.12), 0.5)
    return echo(saturate(x, 5), "gorge", -8, s + 3.4)


@sound("fountain_sink", 2, db=4.0, tail=1.5, pitch=0.0, reach=700.0, size=90.0, caption="caption.fountain_sinks")
def _(i, rng):
    s = 2.6
    e = curve([(0, 0.8), (0.7, 0.6), (1.5, 0.15), (s, 0)], n(s), 0.1)
    b = curve([(0, 0.95), (1.2, 0.45), (s, 0.05)], n(s), 0.1)
    x = pipes(s, [(f, g) for f, g in FLAME_NOTES[:6]], b, 40 + i) * e * 0.35
    x += synth.sweep_filter(synth.noise(s, seed=50 + i, color=-1.0), curve([(0, 1300), (s, 130)], n(s)), 1.0, "low") * e * 2
    return echo(x, "gorge", -7, 5.5)


@sound("gas_fire", 1, loop=True, db=-12.0, pitch=0.04, reach=30.0, size=5.0)
def _(i, rng):
    """Little flames, saying one soft word each, and going out."""
    x = np.zeros(n(16), np.float32)
    for k in range(7):
        s = rng.uniform(0.7, 1.4)
        f = rng.choice([220, 246.9, 293.7, 329.6, 392])
        e = np.sin(np.linspace(0, math.pi, n(s))).astype(np.float32) ** 1.6
        add(x, (pipes(s, [(f, 1.0)], e, k) * 0.35 + flame(rng, s, 0.6, 14) * e * 0.6) * e, n(0.3 + k * 2.2 * rng.uniform(0.92, 1.02)), rng.uniform(0.5, 1.0))
    return x


# --- the Redoubt --------------------------------------------------------------------------


@sound("gate_opens", 1, peak=-1.0, db=4.0, tail=2.0, pitch=0.0, reach=400.0, size=45.0, caption="caption.gate_opens")
def _(i, rng):
    """Two leaves of grey metal, forty metres high. Bolts, a groan, then the weight begins to travel.
    21.6 s, six bars: it stands open when the cue `gate` does."""
    s = 23.0
    x = np.zeros(n(s), np.float32)
    for k, at in enumerate((0.0, 0.9, 1.35, 1.8)):  # the bolts are drawn in the rhythm of the Word
        g = 0.6 if k == 2 else 1.0
        add(x, unit(repitch(events(434339, 1.2)[k], 0.33)), n(at + 0.2), 0.45 * g)
        add(x, thump(38, 0.25, 1.2, 0.8), n(at + 0.2), 0.9 * g)
    m = n(17.5)
    move = curve([(0, 0), (2.5, 0.8), (14, 1.0), (16.8, 0.5), (17.4, 0)], m, 0.3)
    grind = lowpass(synth.noise(17.5, seed=1, color=-1.2), 260) * move * 3.0 * (0.8 + 0.3 * synth.wander(m, 5, rng))
    t = np.arange(m) / SR
    groan = np.zeros(m, np.float32)
    for f, g in ((36, 1.0), (54.5, 0.8), (73, 0.6), (117, 0.35), (163, 0.25)):
        ph = 2 * math.pi * np.cumsum(f * (1 + 0.03 * synth.wander(m, 0.8, rng))) / SR
        groan += (np.sin(ph + 2.2 * np.sin(ph * 0.5)) * g).astype(np.float32)
    squeal = synth.sweep_filter(rng.standard_normal(m).astype(np.float32), 620 + 260 * synth.wander(m, 0.7, rng), 60) * np.clip(synth.wander(m, 0.9, rng), 0, 1)
    add(x, grind + groan * move * 0.16 + squeal * move * 0.35, n(3.6))
    for k in range(34):  # teeth of the engine
        add(x, thump(62, 0.05), n(4.2 + k * 0.45), 0.28)
        add(x, lowpass(clack(rng, 520), 1500), n(4.2 + k * 0.45), 0.10)
    add(x, thump(27, 0.6, 2.5, 1.0), n(21.4), 1.3)
    add(x, unit(repitch(clip(401041)[: n(3)], 0.7)), n(21.3), 0.7)
    return echo(saturate(x, 4), "vast", -9, s + 5)


@sound("gate_shuts", 1, peak=-1.0, db=4.0, tail=2.0, pitch=0.0, reach=400.0, size=45.0)
def _(i, rng):
    x = np.zeros(n(9), np.float32)
    m = n(5.4)
    e = curve([(0, 0), (1.0, 0.7), (5.0, 1.0), (5.4, 0)], m, 0.1)
    add(x, lowpass(synth.noise(5.4, seed=2, color=-1.2), 260) * e * 2.6, 0)
    add(x, thump(26, 0.9, 3.0, 1.2), n(5.3), 1.5)
    add(x, unit(repitch(events(434339, 1.4)[0], 0.26)), n(5.3), 0.7)
    for k, at in enumerate((6.6, 7.5, 7.95, 8.4)):
        add(x, thump(38, 0.2, 1.0, 0.8), n(at - 0.4), 0.6 if k == 2 else 0.9)
    return echo(saturate(x, 4), "vast", -8, 13)


@sound("door_metal", 3, db=-3.0, tail=0.6, reach=50.0, size=6.0)
def _(i, rng):
    x = np.zeros(n(2.4), np.float32)
    add(x, unit(slow(429130, 0.7, 0.2 + 1.5 * i, 1.4 + 1.5 * i)), 0, 0.5)
    add(x, unit(pick((153362,), 0, 0.5)), n(1.4), 0.8)
    add(x, thump(48, 0.12), n(1.4), 0.7)
    return echo(x, "hollow", -12, 3.6)


@sound("gate_meadow", 2, db=-6.0, tail=0.3, pitch=0.0, reach=25.0, size=4.0)
def _(i, rng):
    """It sticks. Lift it, then push. The same gate, badly hung on purpose, in the first scene and the last."""
    x = np.zeros(n(2.8), np.float32)
    wood = synth.modal([172, 318, 540, 905], [1, 0.7, 0.4, 0.2], [0.09, 0.07, 0.05, 0.03], 0.3)
    add(x, wood, n(0.02), 0.5)  # it sticks
    add(x, lowpass(pick((399453,), 0, 0.3), 3000), n(0.05), 0.12)
    add(x, wood * 0.8, n(0.75), 0.6)  # lift
    creak = unit(slow(394673, 1.05, 1.2, 2.7))
    add(x, creak, n(0.95), 0.28)  # push
    add(x, synth.modal([410, 1130, 2240], [1, 0.5, 0.3], [0.12, 0.08, 0.05], 0.2), n(0.78), 0.12)
    return x


@sound("lift_ride", 1, loop=True, db=-8.0, pitch=0.0, reach=40.0, size=8.0)
def _(i, rng):
    s = 9.0
    m = n(s + 1)
    t = np.arange(m) / SR
    hum = sum(np.sin(2 * math.pi * f * t + p) * g for f, p, g in ((55, 0, 1.0), (110, 1, 0.5), (165, 2, 0.3), (221, 0, 0.12))).astype(np.float32)
    air = bandpass(synth.noise(s + 1, seed=5, color=-0.7), 180, 1600) * (0.8 + 0.2 * synth.wander(m, 1.5, rng))
    x = hum * 0.12 + air * 0.9
    for k in range(10):
        add(x, lowpass(clack(rng, 640), 1800), n(0.1 + k * 0.9), 0.09)
    return synth.seamless(x, 1.0)


@sound("lift_stop", 1, db=-6.0, tail=0.6, pitch=0.0, reach=40.0, size=8.0)
def _(i, rng):
    x = np.zeros(n(2.2), np.float32)
    add(x, thump(44, 0.2, 1.0), n(0.05), 1.0)
    add(x, lowpass(unit(events(418213, 0.8)[0]), 3000), n(0.1), 0.5)
    add(x, synth.modal([330, 660, 991], [1, 0.4, 0.2], [1.2, 0.9, 0.6], 1.6), n(0.5), 0.12)
    return x


@sound("instrument", 8, db=-16.0, tail=0.2, pitch=0.03, reach=20.0, size=3.0)
def _(i, rng):
    """A hundred instruments whispering. Eight of the things that they say."""
    x = np.zeros(n(1.6), np.float32)
    if i % 4 == 0:  # an escapement, thinking
        for k in range(9):
            add(x, highpass(clack(rng, 2600), 1500), n(0.16 * k), 0.22 * (1 if k % 2 else 0.7))
    elif i % 4 == 1:  # a needle, settling on glass
        for k in range(6):
            add(x, synth.modal([3100, 5230], [1, 0.4], [0.05, 0.03], 0.1), n(0.1 * k * (1 + 0.1 * k)), 0.3 * 0.7**k)
    elif i % 4 == 2:  # paper, moving on by one line
        add(x, bandpass(rng.standard_normal(n(0.35)).astype(np.float32), 1800, 7000) * env_ad(n(0.35), 0.05, 0.3), 0, 0.16)
        add(x, highpass(clack(rng, 1900), 900), n(0.34), 0.25)
    else:  # a small bell that nobody answers
        add(x, synth.modal(np.array([1318.5, 2637, 3960, 5290]) * (1 if i < 4 else 1.189), [1, 0.5, 0.3, 0.15], [1.1, 0.8, 0.5, 0.3], 1.5), 0, 0.14)
    return x


@sound("instruments", 1, loop=True, db=-14.0, pitch=0.0, reach=60.0, size=9.0, caption="caption.instruments")
def _(i, rng):
    from . import SOUNDS

    make = SOUNDS["instrument"]["make"]
    x = np.zeros(n(31), np.float32)
    for k in range(64):
        add(x, make(int(rng.integers(8)), rng), int(rng.integers(0, n(29))), rng.uniform(0.15, 0.8))
    for k, clk in enumerate((0.72, 0.9, 1.03)):
        for j in range(int(30 / clk)):
            add(x, highpass(clack(rng, 2100 + 300 * k), 1200), n(j * clk), 0.05)
    return synth.seamless(space.reverb(x, "tower", tail=False).mean(axis=1) * 0.5 + x * 0.6, 1.5)


@sound("instruments_stop", 1, db=-9.0, tail=0.5, pitch=0.0, reach=60.0, size=9.0, caption="caption.instruments_stop")
def _(i, rng):
    """In forty years they have never all stopped."""
    x = np.zeros(n(2.0), np.float32)
    for k in range(12):
        add(x, highpass(clack(rng, 1500 + 260 * k), 900), n(1.1 * (k / 12) ** 0.55), 0.35 * (1 - k / 16))
    add(x, synth.modal([392], [1], [0.9], 1.0), n(1.05), 0.05)
    return x


@sound("spyglass_move", 1, loop=True, db=-15.0, pitch=0.02, reach=12.0, size=3.0)
def _(i, rng):
    x = np.zeros(n(4.8), np.float32)
    for k in range(32):
        add(x, highpass(clack(rng, 1700), 1000), n(0.15 * k), 0.14 * rng.uniform(0.7, 1))
    oil = bandpass(rng.standard_normal(n(4.8)).astype(np.float32), 150, 700) * 0.05
    return x + synth.seamless(np.concatenate([oil, oil[: n(0.5)]]), 0.5)


@sound("spyglass_focus", 3, db=-12.0, tail=0.3, reach=12.0, size=3.0)
def _(i, rng):
    x = np.zeros(n(1.0), np.float32)
    for k in range(7):
        add(x, highpass(clack(rng, 1300 + 90 * k), 800), n(0.045 * k), 0.25)
    add(x, synth.modal([880 * 1.122**i, 1760 * 1.122**i], [1, 0.4], [0.6, 0.4], 0.7), n(0.33), 0.09)
    return x


@sound("spyglass_found", 1, db=-12.0, tail=0.6, pitch=0.0)
def _(i, rng):
    x = np.zeros(n(2.0), np.float32)
    for k, f in enumerate((659.26, 987.77)):
        add(x, synth.modal([f, 2 * f, 3.01 * f], [1, 0.4, 0.15], [1.4, 1.0, 0.6], 1.6), n(0.16 * k), 0.3)
    return x


@sound("home_call", 1, peak=-1.0, db=4.0, tail=3.0, pitch=0.0, reach=5000.0, size=700.0, caption="caption.home_call")
def _(i, rng):
    """'A great and deep horn' from the Pyramid. It means: come home. A fifth, and then it falls."""
    s = 9.0
    x = np.zeros(n(s), np.float32)
    for at, d, f, bend in ((0.0, 3.4, 55.0, 1.0), (3.6, 5.2, 82.41, 0.6674)):
        m = n(d)
        f_ = f * curve([(0, 0.94), (0.35, 1.0), (d * 0.62, 1.0), (d * 0.75, bend), (d, bend * 0.99)], m, 0.15)
        ph = 2 * math.pi * np.cumsum(f_) / SR
        brass = sum(np.sin(k * ph + rng.uniform(0, 1)) * k**-0.55 for k in range(1, 22)).astype(np.float32)
        e = curve([(0, 0), (0.5, 0.8), (d * 0.5, 1), (d - 0.5, 0.75), (d, 0)], m, 0.1)
        add(x, synth.sweep_filter(brass, 220 + 900 * e, 1.0, "low") * e, n(at), 0.4)
    return echo(saturate(x, 5), "vast", -4, s + 9)


@sound("lights_out", 2, db=0.0, tail=1.5, pitch=0.0, reach=900.0, size=120.0)
def _(i, rng):
    """A million lamps obey. It comes down the Pyramid floor by floor, like a sigh with switches in it."""
    x = np.zeros(n(4.5), np.float32)
    for k in range(70):
        t = 2.6 * (k / 70) ** 0.8
        add(x, lowpass(clack(rng, 500 + 900 * (1 - k / 70)), 1600), n(t), 0.10 + 0.15 * k / 70)
    f = curve([(0, 110), (2.6, 55), (4.5, 20)], n(4.5), 0.2)
    ph = 2 * math.pi * np.cumsum(f) / SR
    hum = sum(np.sin(k * ph) / k for k in range(1, 7)).astype(np.float32) * curve([(0, 0.6), (2.6, 0.5), (4.2, 0), (4.5, 0)], n(4.5), 0.1)
    add(x, thump(36, 0.3, 1.5), n(2.62), 0.9)
    return echo(x + hum * 0.3, "vast", -8, 8)


@sound("light_on", 1, db=-10.0, tail=0.6, pitch=0.0)
def _(i, rng):
    """One small light, impossibly high above."""
    return synth.modal([1318.5, 1975.5, 2637, 3951], [1, 0.6, 0.4, 0.2], [2.6, 2.0, 1.6, 1.0], 3.2) * curve([(0, 0), (0.03, 1), (3.2, 1)], n(3.2))


# --- the ancient weapons -----------------------------------------------------------------


@sound("guns_wake", 1, db=0.0, tail=0.3, pitch=0.0, reach=3000.0, size=400.0)
def _(i, rng):
    """7.2 s, two bars: three old engines remember what they are for. Then nothing (ch7_260), then `guns_fire`."""
    s = 7.2
    f = curve([(0, 18), (3, 55), (6.4, 220), (7.0, 330), (s, 330)], n(s), 0.3)
    ph = 2 * math.pi * np.cumsum(f) / SR
    e = curve([(0, 0), (1, 0.4), (6.8, 1.0), (7.0, 0.0), (s, 0)], n(s), 0.02)
    x = np.zeros(n(s), np.float32)
    for k, r in enumerate((1.0, 1.4983, 2.0)):
        x += (np.sin(r * ph) + 0.5 * np.sin(2 * r * ph + 1) + 0.35 * np.sin(3.01 * r * ph)).astype(np.float32) * 0.3
    return saturate((x + lowpass(rng.standard_normal(n(s)).astype(np.float32), 400) * 0.6) * e, 5)


@sound("guns_fire", 1, peak=-0.5, db=12.0, tail=3.0, pitch=0.0, reach=6000.0, size=1200.0, caption="caption.guns")
def _(i, rng):
    """'The loudest sound since the world broke open. I had my hands over her ears.' Three, on one breath."""
    s = 9.0
    x = np.zeros(n(s), np.float32)
    for k, at in enumerate((0.0, 0.9, 1.8)):
        add(x, thump(24 + 3 * k, 0.9, 3.0, 2.2), n(at), 1.5)
        add(x, unit(repitch(clip((177556, 430977, 132861)[k])[: n(5)], 0.62)), n(at), 1.1)
        crack = highpass(rng.standard_normal(n(0.4)).astype(np.float32), 700) * env_ad(n(0.4), 0.001, 0.3)
        add(x, crack, n(at), 1.0)
        zap = np.sin(2 * math.pi * np.cumsum(curve([(0, 3400), (0.25, 160), (1.2, 40)], n(1.2))) / SR).astype(np.float32) * env_ad(n(1.2), 0.002, 1.2)
        add(x, zap, n(at), 0.6)
    y = saturate(x, 11)
    return echo(y, "vast", -4, s + 9)


@sound("ears_ringing", 1, db=-12.0, tail=2.0, pitch=0.0)
def _(i, rng):
    s = 6.0
    t = tt(s)
    return ((np.sin(2 * math.pi * 3520 * t) + 0.6 * np.sin(2 * math.pi * 3527 * t)) * curve([(0, 0.0), (0.2, 1), (s, 0)], n(s)) ** 1.6 * 0.3).astype(np.float32) + lowpass(synth.noise(s, seed=4, color=-1.5), 200) * curve([(0, 0.8), (s, 0)], n(s))


# --- the Lesser Redoubt, the Circle, the Road ---------------------------------------------


@sound("conduit_wakes", 1, peak=-2.0, db=2.0, tail=1.5, pitch=0.0, reach=300.0, size=35.0, caption="caption.current_wakes")
def _(i, rng):
    """There was a little life left in the wall. Full at 1.8 s, on the beat of the cue `windows`."""
    s = 4.0
    f = curve([(0, 20), (1.8, 110), (s, 110)], n(s), 0.15)
    ph = 2 * math.pi * np.cumsum(f) / SR
    x = sum(np.sin(k * ph + 0.3 * k) / k**0.9 for k in range(1, 14)).astype(np.float32) * curve([(0, 0), (1.7, 0.9), (2.4, 0.6), (s, 0)], n(s), 0.05)
    for k in range(40):  # ballast after ballast, all the way up
        add(x, synth.modal([1500 + 40 * k, 3100 + 60 * k], [1, 0.5], [0.05, 0.03], 0.1), n(1.0 + 1.8 * (k / 40) ** 0.7), 0.22 * (1 - k / 60))
    add(x, thump(42, 0.3, 1.2), n(1.78), 0.9)
    return echo(saturate(x * 0.6, 4), "hollow", -8, 7)


@sound("conduit_dies", 1, db=-2.0, tail=1.5, pitch=0.0, reach=300.0, size=35.0, caption="caption.current_dies")
def _(i, rng):
    s = 3.2
    ph = 2 * math.pi * np.cumsum(curve([(0, 110), (1.2, 82), (s, 18)], n(s), 0.1)) / SR
    x = sum(np.sin(k * ph) / k for k in range(1, 10)).astype(np.float32) * curve([(0, 0.8), (1.5, 0.45), (s, 0)], n(s), 0.05)
    return echo(x * 0.6, "hollow", -7, 6)


@sound("circle_hum", 1, loop=True, db=-12.0, pitch=0.0, reach=30.0, size=5.0)
def _(i, rng):
    """The Circle that keeps the evil out: two inches thick, and it sings one note."""
    t = tt(8.0)
    x = sum(np.sin(2 * math.pi * f * t + p) * g * (0.75 + 0.25 * np.sin(2 * math.pi * r * t)) for f, p, g, r in
            ((220, 0, 1, 0.125), (220.5, 1, 0.8, 0.25), (330, 2, 0.4, 0.375), (440.25, 3, 0.3, 0.125), (880.5, 1, 0.12, 0.25), (110, 0, 0.7, 0.125)))
    return x.astype(np.float32) * 0.3


@sound("circle_crossed", 1, db=-5.0, tail=1.2, pitch=0.0, reach=60.0, size=9.0)
def _(i, rng):
    s = 3.0
    x = synth.modal([220, 330, 440, 660, 880, 1320], [1, 0.8, 0.7, 0.4, 0.3, 0.15], [2.4, 2.0, 1.7, 1.3, 1.0, 0.7], s) * curve([(0, 0), (0.12, 1), (s, 1)], n(s)) * 0.3
    wind = synth.sweep_filter(synth.noise(s, seed=6, color=-1.0), curve([(0, 200), (1.2, 700), (s, 400)], n(s)), 1.5) * curve([(0, 0), (1.4, 1), (s, 0.0)], n(s), 0.1)
    return echo(x + wind * 1.2, "vast", -9, 5)


@sound("road_moves", 1, loop=True, db=-10.0, pitch=0.0, reach=80.0, size=12.0, caption="caption.road_moves")
def _(i, rng):
    """The Last Road, which carries people who have finished walking. Almost no sound at all."""
    s = 15.0
    x = lowpass(synth.noise(s, seed=8, color=-1.6), 210) * 1.6
    m = n(s)
    x += (np.sin(2 * math.pi * 55 * np.arange(m) / SR) * (0.5 + 0.2 * synth.wander(m, 0.3, rng))).astype(np.float32) * 0.18
    for k in range(20):
        add(x, thump(50, 0.06), n(0.1 + 0.72 * k), 0.10)
    return synth.seamless(x, 1.2)


@sound("road_stops", 1, db=-2.0, tail=0.8, pitch=0.0, reach=200.0, size=20.0)
def _(i, rng):
    s = 2.4
    x = lowpass(synth.noise(s, seed=9, color=-1.2), 380) * curve([(0, 0.7), (1.5, 1.0), (1.75, 0.0), (s, 0)], n(s), 0.03) * 2
    add(x, unit(repitch(events(386213, 0.7)[0], 0.5)), n(1.6), 0.4)
    add(x, thump(34, 0.4, 1.4), n(1.7), 1.2)
    return echo(x, "vast", -9, 5)


@sound("kiln", 1, loop=True, db=-6.0, pitch=0.0, reach=160.0, size=20.0)
def _(i, rng):
    x = unit(slow(395883, 0.5, 0.5, 7.0)) * 0.6
    return synth.seamless(lowpass(x, 700) + flame(rng, len(x) / SR, 2.5, 4)[: len(x)] * 0.7, 1.5)


@sound("drip", 6, db=-14.0, tail=0.4, pitch=0.12, reach=40.0, size=5.0)
def _(i, rng):
    t = tt(0.12)
    f = rng.uniform(700, 1500)
    b = (np.sin(2 * math.pi * np.cumsum(f * (1 + 0.8 * t / 0.12)) / SR) * np.exp(-t / 0.02) * np.clip(t / 0.002, 0, 1)).astype(np.float32)
    x = np.zeros(n(0.3), np.float32)
    add(x, b, 0, 1)
    add(x, b[: n(0.06)], n(rng.uniform(0.06, 0.12)), 0.35)
    return echo(x, "hollow", -7, 2.6)


@sound("army_march", 1, loop=True, db=-2.0, pitch=0.0, reach=300.0, size=30.0)
def _(i, rng):
    """An army walks out. In step with the bar: left at 0, right at 1.8."""
    x = np.zeros(n(14.4), np.float32)
    for b in range(4):
        for at in (0.0, 0.9, 1.8, 2.7):
            for k in range(26):
                t = n(b * 3.6 + at + max(0, rng.normal(0.03, 0.025)))
                y = pick((422756, 422762, 421134), int(rng.integers(30)), 0.25)
                add(x, lowpass(y, rng.uniform(900, 4000)), t % len(x), rng.uniform(0.03, 0.14))
            add(x, thump(48, 0.1), n(b * 3.6 + at), 0.5)
    y = space.reverb(np.concatenate([x, x]), "vast", tail=False).mean(axis=1)[len(x) :]
    return x + y * 0.4
