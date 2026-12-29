"""What lives in the dark. Real animals, slowed until they are not animals any more, and a few things
that were never alive. Every attack has a sound of its own that comes before it."""

from __future__ import annotations

import math

import numpy as np

from lib import space, synth
from lib.core import SR, add, bandpass, curve, db, env_ad, fade, follow, highpass, lowpass, n, saturate, seeded, tt

from . import sound
from .foley import crumbs, echo, thump
from .sources import clip, events, pick, repitch

BEAST = dict(bus="Creatures", pitch=0.06, reach=90.0, size=9.0)


def throat(x, size=1.0, wet=0.7):
    """A bigger animal: a long chest and a wide mouth, whatever went in."""
    y = np.zeros_like(x)
    for f, g, w in ((120, 1.0, 60), (290, 0.9, 90), (640, 0.7, 160), (1350, 0.45, 300), (2600, 0.25, 500)):
        y += bandpass(x, f / size * 0.8, f / size * 1.25, 1) * g
    return x * (1 - wet) + y * wet * 1.6


def slow(id, ratio, a=0.0, b=None, clean=1.0):
    x = clip(id, clean)
    x = x[n(a) : None if b is None else n(b)]
    return repitch(x, ratio)


def unit(x):
    return x / (np.abs(x).max() + 1e-9)


# --- Night-Hounds: heard long before they are seen ------------------------------------


@sound("hound_step", 6, db=-12.0, **{**BEAST, "reach": 45.0, "size": 5.0})
def _(i, rng):
    """Pads as big as plates, and claws that do not go in."""
    x = np.zeros(n(0.4), np.float32)
    add(x, thump(74 * rng.uniform(0.9, 1.1), 0.05), 0, 0.8)
    add(x, lowpass(pick((335181, 431893), i, 0.25), 2200), 0, 0.5)
    for k in range(3):
        add(x, synth.modal([2300 * rng.uniform(0.9, 1.2), 4100], [1, 0.5], [0.02, 0.012], 0.05), n(0.004 + 0.011 * k * rng.uniform(0.6, 1.3)), 0.12)
    return x


@sound("hound_pant", 1, loop=True, db=-9.0, pitch=0.03, **{k: v for k, v in BEAST.items() if k != "pitch"})
def _(i, rng):
    x = slow(221496, 0.55, 0.5, 9.0)
    y = throat(x, 1.4)
    return synth.seamless(unit(y), 1.2) * 0.8


@sound("hound_sniff", 4, db=-12.0, tail=0.1, **{**BEAST, "reach": 40.0})
def _(i, rng):
    x = pick((260248, 353107), i, 0.8)
    return throat(repitch(x, 0.62), 1.3, 0.5)


@sound("hound_growl", 4, db=-2.0, tail=0.2, caption="caption.hound_growl", **{**BEAST, "size": 11.0})
def _(i, rng):
    """The tell: 0.6 s of this, and then it comes. It rises, so that you know when."""
    src = ((337167, 0.8), (372533, 0.3), (395921, 1.0), (337167, 5.2))[i]
    x = unit(slow(src[0], 0.6 if i else 0.55, src[1], src[1] + 0.8))[: n(1.25)]
    t = np.arange(len(x)) / SR
    flap = 0.55 + 0.45 * np.sign(np.sin(2 * math.pi * np.cumsum(27 + 9 * t) / SR))
    low = sum(np.sin(2 * math.pi * k * 52 * t + rng.uniform(0, 6)) / k for k in range(1, 9)).astype(np.float32) * lowpass(flap.astype(np.float32), 300)
    e = np.interp(t, [0, 0.08, 0.6, 0.85, 1.3], [0, 0.55, 1.0, 0.7, 0]).astype(np.float32)
    return saturate((throat(x, 1.5) + low * 0.35) * e, 6)


@sound("hound_lunge", 4, db=0.0, tail=0.15, **{**BEAST, "size": 11.0})
def _(i, rng):
    x = unit(slow((395921, 427871, 185069, 427871)[i], 0.58, (2.2, 1.5, 0.2, 7.4)[i], (2.9, 2.2, 1.1, 8.1)[i]))[: n(0.85)]
    e = np.interp(np.arange(len(x)) / SR, [0, 0.03, 0.4, 0.85], [0, 1, 0.8, 0]).astype(np.float32)
    return saturate(throat(x, 1.4) * e, 8)


@sound("hound_bite", 4, db=-2.0, **BEAST)
def _(i, rng):
    x = np.zeros(n(0.45), np.float32)
    for k, at in enumerate((0.0, 0.006, 0.015)):
        add(x, synth.modal(np.array([720, 1540, 2660, 4300]) * rng.uniform(0.85, 1.15), [1, 0.8, 0.6, 0.4], [0.035, 0.025, 0.018, 0.012], 0.1), n(at), 0.5 - 0.1 * k)
    add(x, thump(96, 0.04), 0, 0.7)
    add(x, throat(pick((395921,), i, 0.35)), n(0.01), 0.4)
    return x


@sound("hound_hurt", 4, db=-2.0, tail=0.2, **BEAST)
def _(i, rng):
    x = unit(repitch(events(427871, 0.5)[i % 6], 0.72 + 0.05 * i))
    k = len(x)
    up = x * np.interp(np.arange(k), [0, k * 0.1, k], [0.2, 1, 0]).astype(np.float32)
    return throat(up, 1.2)


@sound("hound_die", 3, db=-3.0, tail=0.4, **BEAST)
def _(i, rng):
    x = unit(slow((337167, 372533, 395921)[i], 0.42, (2.0, 1.2, 4.0)[i], (2.9, 2.1, 4.9)[i]))
    t = np.arange(len(x)) / SR
    y = throat(x, 1.7) * np.interp(t, [0, 0.05, 0.6, t[-1]], [0, 1, 0.5, 0]).astype(np.float32)
    add(y, thump(50, 0.1), n(min(1.1, t[-1] * 0.6)), 0.7)
    return y


def _howl(i, rng):
    src = ((398430, 0.0, 7.6), (399186, 0.0, 4.6), (380156, 0.2, 6.0), (399184, 0.1, 3.3))[i % 4]
    x = unit(slow(src[0], 0.62 - 0.03 * (i % 3), src[1], src[2]))
    # A second throat, not quite with the first. It is not a wolf.
    y = unit(slow(src[0], 0.47, src[1], src[2]))
    out = x.copy()
    add(out, y, n(0.06), 0.55)
    return throat(out, 1.25, 0.45)


@sound("hound_howl", 4, db=2.0, tail=1.2, caption="caption.hound_howl", **{**BEAST, "pitch": 0.03, "reach": 420.0, "size": 45.0})
def _(i, rng):
    x = fade(_howl(i, rng), 0.12, 0.6)
    return echo(x, "vast", -6, len(x) / SR + 3.5)


@sound("hound_pack", 3, db=-4.0, tail=1.5, caption="caption.hound_bay", **{**BEAST, "pitch": 0.03, "reach": 700.0, "size": 90.0})
def _(i, rng):
    """The answer. You did not know there were others; there are others on both sides."""
    x = np.zeros(n(9), np.float32)
    for k in range(6):
        h = lowpass(_howl(i + k, rng), rng.uniform(700, 1700), 1)
        add(x, repitch(h, rng.uniform(0.88, 1.16)), n(0.3 + 0.75 * k * rng.uniform(0.8, 1.2)), rng.uniform(0.25, 0.7))
    return space.reverb(x, "vast", tail=False).mean(axis=1) * 0.7 + x * 0.25


@sound("hound_worry", 4, db=-6.0, tail=0.2, caption="caption.hound_breath", **{**BEAST, "reach": 60.0})
def _(i, rng):
    """It has lost you and does not like it: breath, whine, breath."""
    a = throat(slow(221496, 0.55, 2.0 * i + 0.4, 2.0 * i + 1.3), 1.4)
    w = unit(slow(337167, 0.8, 8.0 + i, 8.5 + i))
    x = np.zeros(n(2.0), np.float32)
    add(x, unit(a), 0, 0.7)
    add(x, highpass(w, 400), n(0.9), 0.35)
    return x


@sound("hound_alert", 4, db=-4.0, tail=0.15, **BEAST)
def _(i, rng):
    """The head comes up. A huff, and then it holds its breath."""
    x = np.zeros(n(0.9), np.float32)
    s = 0.22
    add(x, throat(bandpass(rng.standard_normal(n(s)).astype(np.float32), 150, 1800) * env_ad(n(s), 0.015, 0.22), 1.3), 0, 1.0)
    add(x, unit(repitch(events(427871, 0.3)[7 + i], 0.6)) * 0.6, n(0.02), 0.7)
    add(x, unit(throat(repitch(pick((353107,), i, 0.3), 0.6), 1.3)), n(0.42), 0.25)
    return x


@sound("hound_answer", 4, db=-2.0, tail=1.2, caption="caption.hound_howl", **{**BEAST, "pitch": 0.04, "reach": 420.0, "size": 45.0})
def _(i, rng):
    """One of the others, from further off: shorter, and lower, and it has understood."""
    x = _howl((0, 1, 3, 0)[i], rng)[: n(3.4)]
    return echo(lowpass(fade(repitch(x, 0.92), 0.15, 0.9), 1500, 1), "vast", -3, 6.5)


@sound("hound_menace", 5, db=-9.0, tail=0.25, caption="caption.hound_growl", **{**BEAST, "reach": 60.0})
def _(i, rng):
    """Circling. Not yet: this one is level, and does not rise. The one that rises is the one to roll from."""
    src = ((337167, 2.0), (372533, 2.2), (337167, 9.0), (395921, 5.0), (337167, 6.4))[i]
    x = unit(slow(src[0], 0.5, src[1], src[1] + 0.85))
    t = np.arange(len(x)) / SR
    return lowpass(throat(x, 1.6), 1400, 1) * np.interp(t, [0, 0.3, t[-1] * 0.7, t[-1]], [0, 0.8, 0.7, 0]).astype(np.float32)


@sound("hound_whimper", 4, db=-7.0, tail=0.2, **{**BEAST, "reach": 60.0})
def _(i, rng):
    x = np.zeros(n(1.5), np.float32)
    for k in range(3):
        s = 0.3
        f = curve([(0, 520 - 40 * k), (0.1, 690 - 50 * k), (s, 430 - 30 * k)], n(s), 0.03) * rng.uniform(0.95, 1.05)
        v = np.sin(2 * math.pi * np.cumsum(f) / SR) + 0.4 * np.sin(4 * math.pi * np.cumsum(f) / SR)
        v = v.astype(np.float32) * (0.75 + 0.25 * np.sin(2 * math.pi * 24 * tt(s))).astype(np.float32) + 0.35 * bandpass(rng.standard_normal(n(s)).astype(np.float32), 700, 2400)
        add(x, v * env_ad(n(s), 0.05, 0.32), n(0.36 * k * rng.uniform(0.9, 1.1)), 0.8**k)
    add(x, unit(slow(337167, 0.75, 8.0 + i, 8.6 + i)), 0, 0.35)
    return x


@sound("hound_crash", 3, db=0.0, tail=0.3, **{**BEAST, "size": 11.0})
def _(i, rng):
    """It leapt, and you were not there. A horse's weight of bone meets the ground."""
    x = np.zeros(n(1.3), np.float32)
    add(x, thump(58, 0.12), 0, 1.0)
    add(x, thump(84, 0.07), n(0.09), 0.8)
    add(x, pick((419931, 398778), i, 0.45), 0, 0.7)
    add(x, crumbs(rng, 0.9, 600, 500, 3600, 0.25), n(0.02), 0.9)
    add(x, throat(unit(repitch(events(427871, 0.4)[3 + i], 0.62)), 1.4), n(0.05), 0.55)
    return x


# --- Humpt Men: somebody breathing through his mouth ------------------------------------


@sound("humpt_step", 6, db=-10.0, **{**BEAST, "reach": 40.0, "size": 5.0})
def _(i, rng):
    x = np.zeros(n(0.5), np.float32)
    add(x, thump(56, 0.08), 0, 0.9)
    add(x, lowpass(pick((335181, 376797), i, 0.35), 1700), 0, 0.55)
    add(x, lowpass(pick((376797,), i + 3, 0.3), 1400), n(0.12), 0.25)  # it drags its heel
    return x


def _voice(rng, seconds, f0, vowels, rough=0.4, breath=0.25):
    """A throat that was nearly human: pulses, a torn edge, and a mouth that changes shape."""
    m = n(seconds)
    f = curve([(t, v) for t, v in f0], m, 0.04) * (1 + 0.02 * lowpass(rng.standard_normal(m).astype(np.float32), 12) * 20)
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1) - 1
    sub = 2 * ((ph / 2) % 1) - 1
    tear = 1 + rough * np.sign(np.sin(2 * math.pi * ph * 0.5)) * 0.5
    src = lowpass(((saw * 0.7 + sub * 0.5) * tear).astype(np.float32), 3500) + breath * rng.standard_normal(m).astype(np.float32)
    out = np.zeros(m, np.float32)
    for k in range(3):
        hz = curve([(t, v[k]) for t, v in vowels], m, 0.05)
        out += synth.sweep_filter(src, hz, 6 - k) * (1.0, 0.7, 0.35)[k]
    return out


@sound("humpt_breath", 1, loop=True, db=-11.0, **{**BEAST, "reach": 35.0, "size": 4.0})
def _(i, rng):
    x = np.zeros(n(8.4), np.float32)
    for k in range(3):
        s = 1.15
        a = bandpass(rng.standard_normal(n(s)).astype(np.float32), 260, 900) * np.sin(np.linspace(0, math.pi, n(s))).astype(np.float32) ** 1.3
        wet = 1 + 0.8 * np.sign(lowpass(rng.standard_normal(n(s)).astype(np.float32), 24))
        add(x, a * 0.8, n(k * 2.8 + 0.05))
        add(x, lowpass(a * wet.astype(np.float32), 700) * 1.3, n(k * 2.8 + 1.35))
    return x


@sound("humpt_grunt", 6, db=-4.0, tail=0.15, caption="caption.humpt_grunt", **BEAST)
def _(i, rng):
    s = 0.42 + 0.07 * (i % 3)
    f = 74 + 7 * (i % 4)
    x = _voice(rng, s, [(0, f * 1.2), (0.1, f * 1.4), (s, f * 0.8)], [(0, (340, 900, 2100)), (0.15, (480, 1050, 2300)), (s, (320, 760, 2000))])
    return saturate(x * env_ad(n(s), 0.03, s * 1.3), 8)


@sound("humpt_call", 5, db=0.0, tail=0.5, **{**BEAST, "reach": 160.0, "size": 16.0})
def _(i, rng):
    """To the others. Two notes, like a question that has been in the ground."""
    s = 1.35
    f = 88 + 6 * i
    x = _voice(rng, s, [(0, f), (0.45, f * 1.1), (0.6, f * 1.62), (1.0, f * 1.5), (s, f * 1.05)], [(0, (380, 780, 2200)), (0.5, (420, 860, 2200)), (0.7, (640, 1150, 2500)), (s, (430, 820, 2200))], 0.5)
    y = saturate(x * curve([(0, 0), (0.06, 0.8), (0.5, 0.45), (0.62, 1), (1.0, 0.7), (s, 0)], n(s), 0.02), 8)
    return echo(y, "vast", -13, 3.0)


@sound("humpt_roar", 4, db=0.0, tail=0.15, **BEAST)
def _(i, rng):
    s = 0.7
    x = _voice(rng, s, [(0, 95), (0.12, 170 + 10 * i), (s, 88)], [(0, (450, 1000, 2300)), (0.14, (720, 1300, 2600)), (s, (400, 850, 2100))], 0.8, 0.5)
    return saturate(x * env_ad(n(s), 0.05, 0.8), 10)


@sound("humpt_cry", 4, db=-2.0, tail=0.2, **BEAST)
def _(i, rng):
    """The light hurts it. You could almost be sorry."""
    s = 0.8
    x = _voice(rng, s, [(0, 210), (0.15, 260 + 12 * i), (0.4, 190), (s, 120)], [(0, (520, 1500, 2600)), (0.3, (620, 1350, 2500)), (s, (400, 1000, 2200))], 0.6, 0.45)
    return x * curve([(0, 0), (0.03, 1), (0.3, 0.7), (0.45, 0.25), (0.55, 0.4), (s, 0)], n(s), 0.02)


@sound("humpt_fall", 3, db=-3.0, tail=0.4, **BEAST)
def _(i, rng):
    s = 1.5
    x = _voice(rng, s, [(0, 130), (0.3, 105), (s, 52)], [(0, (560, 1100, 2300)), (0.6, (430, 850, 2100)), (s, (300, 650, 1900))], 0.7, 0.6)
    y = x * curve([(0, 0), (0.04, 1), (0.6, 0.5), (s, 0)], n(s), 0.02)
    add(y, thump(48, 0.12), n(0.95), 0.8)
    return y


@sound("humpt_throw", 3, db=-7.0, caption="caption.humpt_stone", **BEAST)
def _(i, rng):
    s = 0.5
    v = _voice(rng, s, [(0, 90), (0.2, 125), (s, 80)], [(0, (430, 950, 2200)), (s, (380, 800, 2100))], 0.4, 0.5) * env_ad(n(s), 0.1, 0.5)
    w = synth.sweep_filter(rng.standard_normal(n(s)).astype(np.float32), curve([(0, 300), (0.28, 900), (s, 350)], n(s)), 1.3) * np.exp(-(((tt(s) - 0.26) / 0.07) ** 2)).astype(np.float32)
    return v * 0.6 + w * 0.9


@sound("humpt_laugh", 3, db=-8.0, tail=0.3, **{**BEAST, "reach": 60.0})
def _(i, rng):
    """Curious and cruel. It has heard laughing and is trying it out."""
    x = np.zeros(n(1.6), np.float32)
    for k in range(4 + i % 2):
        s = 0.17
        add(x, _voice(rng, s, [(0, 118 - 7 * k), (s, 92 - 6 * k)], [(0, (520, 1000, 2300)), (s, (420, 850, 2100))], 0.5, 0.5) * env_ad(n(s), 0.02, 0.2), n(0.27 * k * rng.uniform(0.95, 1.08)), 0.9**k)
    return x


@sound("humpt_hurt", 5, db=-2.0, tail=0.15, **BEAST)
def _(i, rng):
    s = 0.5
    f = 118 + 11 * i
    x = _voice(rng, s, [(0, f), (0.06, f * 1.5), (s, f * 0.75)], [(0, (560, 1250, 2500)), (0.1, (680, 1400, 2600)), (s, (430, 900, 2200))], 0.7, 0.5)
    return saturate(x * env_ad(n(s), 0.02, 0.5), 7)


@sound("humpt_moan", 4, db=-6.0, tail=0.4, **{**BEAST, "reach": 70.0})
def _(i, rng):
    """It has taken hold of one of its own, to carry it away. It is not a sound you wanted to hear."""
    s = 1.9
    f = 92 + 6 * i
    x = _voice(rng, s, [(0, f * 0.95), (0.5, f * 1.22), (1.2, f * 1.05), (s, f * 0.78)], [(0, (330, 720, 2100)), (0.6, (460, 860, 2200)), (s, (310, 640, 2000))], 0.18, 0.3)
    return x * curve([(0, 0), (0.35, 0.8), (1.1, 0.6), (s, 0)], n(s), 0.05)


@sound("humpt_mutter", 6, db=-10.0, tail=0.2, **{**BEAST, "reach": 40.0})
def _(i, rng):
    """Nearly words. It has lost him and is telling itself so."""
    x = np.zeros(n(1.7), np.float32)
    t = 0.0
    for _ in range(4 + i % 3):
        s = rng.uniform(0.13, 0.26)
        f = 78 * rng.uniform(0.85, 1.25)
        a, b = (rng.uniform(300, 620), rng.uniform(700, 1500), 2200), (rng.uniform(300, 620), rng.uniform(700, 1500), 2100)
        add(x, _voice(rng, s, [(0, f * 1.1), (s, f * 0.85)], [(0, a), (s, b)], 0.35, 0.35) * env_ad(n(s), 0.03, s * 1.3), n(t), rng.uniform(0.5, 1.0))
        t += s * rng.uniform(0.9, 1.5)
    return lowpass(x, 2600, 1)


@sound("humpt_sniff", 5, db=-12.0, tail=0.1, **{**BEAST, "reach": 35.0})
def _(i, rng):
    """Somebody trying the air, with a wet nose and no manners."""
    x = np.zeros(n(1.1), np.float32)
    for k in range(2 + i % 2):
        s = rng.uniform(0.16, 0.26)
        b = bandpass(rng.standard_normal(n(s)).astype(np.float32), 480, 2600) * np.sin(np.linspace(0, math.pi, n(s))).astype(np.float32) ** 0.8
        flutter = 1 + 0.6 * np.sign(lowpass(rng.standard_normal(n(s)).astype(np.float32), 45)).astype(np.float32)
        add(x, b * flutter, n(0.32 * k * rng.uniform(0.9, 1.1)), rng.uniform(0.6, 1.0))
    return x


@sound("humpt_rush", 4, db=-1.0, tail=0.2, **BEAST)
def _(i, rng):
    """It has decided. Breath, and a run-up in the throat."""
    x = np.zeros(n(1.2), np.float32)
    for k in range(3):
        s = 0.27
        f = (86 + 5 * i) * (1 + 0.16 * k)
        add(x, saturate(_voice(rng, s, [(0, f), (0.08, f * 1.25), (s, f * 0.9)], [(0, (420, 900, 2200)), (s, (520, 1050, 2300))], 0.5, 0.6) * env_ad(n(s), 0.03, 0.3), 6), n(0.29 * k), 0.6 + 0.2 * k)
    return x


@sound("humpt_swing", 4, db=-3.0, tail=0.1, **BEAST)
def _(i, rng):
    s = 0.5
    w = synth.sweep_filter(rng.standard_normal(n(s)).astype(np.float32), curve([(0, 260), (0.16, 1000), (s, 280)], n(s)), 1.1) * np.exp(-(((tt(s) - 0.15) / 0.075) ** 2)).astype(np.float32)
    v = _voice(rng, 0.35, [(0, 150), (0.35, 95)], [(0, (600, 1150, 2400)), (0.35, (420, 850, 2100))], 0.6, 0.6) * env_ad(n(0.35), 0.03, 0.36)
    x = w * 1.4
    add(x, v, n(0.03), 0.6)
    return x


# --- Giants -------------------------------------------------------------------------------


@sound("giant_step", 4, db=2.0, tail=0.6, caption="caption.giant_tread", **{**BEAST, "pitch": 0.03, "reach": 260.0, "size": 28.0})
def _(i, rng):
    x = np.zeros(n(2.4), np.float32)
    add(x, thump(33, 0.28, 1.5, 0.9), 0, 1.2)
    # Most speakers cannot say 33 Hz: the weight has to be heard an octave or two up as well.
    add(x, thump(66, 0.16, 0.7), 0, 1.0)
    add(x, thump(121, 0.07, 0.4), 0, 0.7)
    add(x, lowpass(repitch(events(400997, 0.8)[i % 6], 0.8), 900), 0, 0.9)
    add(x, crumbs(rng, 1.4, 420, 400, 2600, 0.35), n(0.03), 0.9)
    return echo(x, "vast", -12, 3.4)


@sound("giant_breath", 1, loop=True, db=-2.0, **{**BEAST, "pitch": 0.0, "reach": 110.0, "size": 14.0})
def _(i, rng):
    x = np.zeros(n(14.4), np.float32)
    for k in range(2):
        for at, s, lo, hi, g in ((0.1, 2.9, 90, 420, 0.8), (3.4, 3.5, 60, 300, 1.2)):
            b = bandpass(rng.standard_normal(n(s)).astype(np.float32), lo, hi) * np.sin(np.linspace(0, math.pi, n(s))).astype(np.float32) ** 1.5
            rattle = 1 + 0.5 * np.sin(2 * math.pi * np.cumsum(np.full(n(s), 17.0)) / SR + 2 * lowpass(rng.standard_normal(n(s)).astype(np.float32), 3) * 30)
            add(x, b * rattle.astype(np.float32), n(k * 7.2 + at), g)
    return x


@sound("giant_notice", 3, db=3.0, tail=0.8, caption="caption.giant_voice", **{**BEAST, "pitch": 0.03, "reach": 300.0, "size": 30.0})
def _(i, rng):
    didg = unit(slow((275295, 275283, 275300)[i], 0.6, 0.2, 3.2))
    s = min(4.0, len(didg) / SR)
    v = _voice(rng, s, [(0, 38), (0.6, 47 + 3 * i), (1.6, 42), (s, 33)], [(0, (260, 520, 1200)), (1.0, (340, 700, 1500)), (s, (240, 480, 1100))], 0.7, 0.2)
    y = saturate((didg[: n(s)] * 0.8 + v * 0.9) * curve([(0, 0), (0.25, 1), (s * 0.6, 0.8), (s, 0)], n(s), 0.05), 7)
    return echo(y, "vast", -10, s + 2.5)


@sound("giant_groan", 2, db=1.0, tail=0.2, **{**BEAST, "reach": 160.0, "size": 20.0})
def _(i, rng):
    """The tell of the blow: a breath drawn by something the size of a house."""
    s = 1.1
    b = bandpass(rng.standard_normal(n(s)).astype(np.float32), 120, 900) * curve([(0, 0), (0.85, 1), (1.0, 0.2), (s, 0)], n(s), 0.03)
    v = _voice(rng, s, [(0, 36), (s, 58)], [(0, (240, 500, 1200)), (s, (420, 800, 1600))], 0.6, 0.2) * curve([(0, 0), (0.9, 0.9), (s, 0)], n(s), 0.03)
    return b * 0.9 + v * 0.8


@sound("giant_slam", 3, peak=-1.0, db=6.0, tail=0.8, **{**BEAST, "pitch": 0.03, "reach": 300.0, "size": 30.0})
def _(i, rng):
    x = np.zeros(n(3.0), np.float32)
    add(x, thump(29, 0.4, 2.0, 1.2), 0, 1.4)
    add(x, lowpass(unit(clip(177556)[: n(2.5)]), 2600), 0, 0.8)
    add(x, crumbs(rng, 2.2, 900, 500, 5000, 0.5), n(0.02), 0.9)
    return echo(saturate(x, 6), "vast", -9, 4.5)


@sound("giant_reel", 2, db=3.0, tail=0.6, **{**BEAST, "reach": 260.0, "size": 28.0})
def _(i, rng):
    x = np.zeros(n(3.4), np.float32)
    s = 1.6
    add(x, _voice(rng, s, [(0, 70), (0.3, 62), (s, 40)], [(0, (420, 800, 1700)), (s, (260, 520, 1200))], 0.8, 0.3) * env_ad(n(s), 0.04, 1.7), 0, 1.0)
    for at, g in ((0.5, 0.8), (1.15, 1.0)):
        add(x, thump(32, 0.26, 1.4, 0.9), n(at), g)
    return echo(x, "vast", -11, 4.5)


@sound("giant_wonder", 3, db=0.0, tail=0.7, **{**BEAST, "pitch": 0.03, "reach": 220.0, "size": 26.0})
def _(i, rng):
    """It thought it heard something. A long, slow, low question."""
    s = 2.4
    f = 40 + 3 * i
    x = _voice(rng, s, [(0, f), (1.0, f * 0.96), (1.7, f * 1.3), (s, f * 1.42)], [(0, (230, 480, 1100)), (1.4, (280, 560, 1200)), (s, (330, 640, 1300))], 0.35, 0.12)
    return echo(saturate(x * curve([(0, 0), (0.4, 0.8), (1.7, 1), (s, 0)], n(s), 0.05), 4), "vast", -12, 4.6)


@sound("giant_annoyed", 3, db=1.0, tail=0.5, **{**BEAST, "pitch": 0.03, "reach": 220.0, "size": 26.0})
def _(i, rng):
    s = 1.1
    f = 56 + 5 * i
    x = _voice(rng, s, [(0, f), (0.15, f * 1.35), (s, f * 0.7)], [(0, (380, 760, 1600)), (0.2, (470, 900, 1800)), (s, (260, 540, 1200))], 0.8, 0.35)
    return echo(saturate(x * env_ad(n(s), 0.05, 1.2), 7), "vast", -13, 3.2)


@sound("giant_swing", 3, db=2.0, tail=0.4, **{**BEAST, "reach": 200.0, "size": 26.0})
def _(i, rng):
    """An arm as long as a street lamp, coming down."""
    s = 0.95
    w = synth.sweep_filter(synth.noise(s, seed=70 + i, color=-0.6), curve([(0, 90), (0.42, 520), (0.6, 300), (s, 110)], n(s), 0.03), 0.9) * np.exp(-(((tt(s) - 0.42) / 0.16) ** 2)).astype(np.float32)
    return echo(w, "vast", -14, 2.4)


@sound("giant_work", 5, db=-2.0, tail=1.0, **{**BEAST, "reach": 260.0, "size": 24.0})
def _(i, rng):
    """Tending the Kilns: a load set down, a door of iron, a rake through coals. A hundred thousand years of it."""
    x = np.zeros(n(3.2), np.float32)
    if i % 3 == 0:
        add(x, thump(44, 0.2, 1.0), 0, 1.0)
        add(x, unit(repitch(pick((386213, 386218), i, 0.8), 0.42)), n(0.03), 0.6)
        add(x, crumbs(rng, 1.6, 260, 400, 2600, 0.4), n(0.05), 0.8)
    elif i % 3 == 1:
        add(x, unit(slow(429130, 0.42, 0.3, 1.5)), 0, 0.45)
        add(x, unit(repitch(events(434339, 1.2)[i], 0.3)), n(1.5), 0.6)
        add(x, thump(52, 0.15, 0.8), n(1.5), 0.8)
    else:
        for k in range(3):
            add(x, unit(repitch(pick((390858, 419931), k + i, 0.45), 0.5)), n(0.1 + 0.75 * k), 0.6)
        add(x, crumbs(rng, 2.6, 500, 600, 3600, 1.2), 0, 0.7)
    return echo(x, "vast", -9, 5.0)


# --- Silent Ones: sounds that take sound away --------------------------------------------


@sound("silent_near", 1, loop=True, db=-8.0, pitch=0.0, reach=34.0, size=7.0, bus="Voice", caption="caption.silent_near")
def _(i, rng):
    """An absence. A pressure on the ears, and the high thin tone you hear in a sealed room. It is on the
    Voice bus because `Audio.hush` empties the World while it plays."""
    s = 12.0
    t = tt(s)
    press = sum(np.sin(2 * math.pi * f * t + p) for f, p in ((31.0, 0), (31.25, 1.0), (46.5, 2.0))) * 0.33
    tone = (np.sin(2 * math.pi * 7920 * t) + np.sin(2 * math.pi * 7922.5 * t)) * 0.010 + np.sin(2 * math.pi * 3010 * t) * 0.003
    wool = lowpass(synth.noise(s + 1.0, seed=3, color=-2.0), 90)
    return press.astype(np.float32) * 0.5 + tone.astype(np.float32) + synth.seamless(wool, 1.0) * 0.8


@sound("silent_turn", 2, db=-4.0, tail=0.5, pitch=0.0, reach=60.0, size=10.0, bus="Voice")
def _(i, rng):
    """It has noticed. Everything is drawn in, like a breath played backwards, and stops."""
    s = 1.9
    air = synth.sweep_filter(rng.standard_normal(n(s)).astype(np.float32), curve([(0, 260), (1.5, 1900 + 200 * i), (s, 2400)], n(s)), 2.5)
    e = curve([(0, 0), (1.52, 1.0), (1.56, 0.0), (s, 0)], n(s)) ** 2.2
    back = synth.modal([233, 466, 698, 1397], [1, 0.6, 0.4, 0.2], [1.3, 1.1, 0.9, 0.7], 1.54)[::-1]
    x = air * e * 0.5
    add(x, back, 0, 0.22)
    return x


@sound("silent_reach", 2, db=0.0, tail=0.4, pitch=0.0, reach=60.0, size=10.0, bus="Voice")
def _(i, rng):
    """The hand comes out of the shroud. One glass note that swells and swells, with nothing around it: run."""
    s = 2.2
    t = tt(s)
    e = curve([(0, 0), (0.2, 0.25), (1.7, 1.0), (1.95, 0.0), (s, 0)], n(s), 0.03) ** 1.5
    x = sum(np.sin(2 * math.pi * f * t * (1 + 0.004 * np.sin(2 * math.pi * 5.5 * t))) * g for f, g in ((466.16, 1.0), (493.88, 0.7), (932.3, 0.4), (1396.9 + 9 * i, 0.3), (2489, 0.12)))
    sub = np.sin(2 * math.pi * np.cumsum(curve([(0, 30), (1.9, 62), (s, 62)], n(s))) / SR)
    return (x * 0.22 + sub * 0.5).astype(np.float32) * e


@sound("silent_gone", 1, db=-10.0, tail=0.8, pitch=0.0, reach=60.0, size=10.0, bus="Voice", caption="caption.silent_gone")
def _(i, rng):
    s = 2.6
    return synth.sweep_filter(synth.noise(s, seed=9, color=-1.0), curve([(0, 180), (1.2, 900), (s, 500)], n(s)), 1.2) * curve([(0, 0), (0.7, 1), (s, 0)], n(s), 0.1)


@sound("eyes_scatter", 4, db=-7.0, tail=0.2, **{**BEAST, "reach": 50.0, "size": 6.0})
def _(i, rng):
    """Small things that were only looking. Many quick feet, going every way at once."""
    x = np.zeros(n(1.7), np.float32)
    for _ in range(5):
        t, gap, g = rng.uniform(0, 0.25), rng.uniform(0.045, 0.075), rng.uniform(0.4, 1.0)
        while t < 1.3 and g > 0.05:
            add(x, thump(rng.uniform(150, 260), 0.012, 0.06), n(t), 0.5 * g)
            add(x, crumbs(rng, 0.05, 900, 900, 4200, 0.02), n(t), 1.1 * g)
            t += gap * rng.uniform(0.8, 1.2)
            g *= 0.88
    for k in range(3):
        s = rng.uniform(0.05, 0.1)
        f = curve([(0, 1500), (s * 0.4, 2300), (s, 1700)], n(s)) * rng.uniform(0.8, 1.3)
        add(x, (np.sin(2 * math.pi * np.cumsum(f) / SR)).astype(np.float32) * env_ad(n(s), 0.01, s), n(rng.uniform(0, 0.5)), 0.12)
    return x


# --- the Watcher that listens -------------------------------------------------------------


@sound("watcher_ear", 3, db=2.0, tail=0.8, pitch=0.02, reach=900.0, size=120.0, bus="Creatures", caption="caption.ear_stirs")
def _(i, rng):
    """Hide the thickness of a street, moving: a sail, a tree, a ship."""
    s = 4.2
    creak = synth.modal(np.array([41, 63, 88, 131, 204, 310]) * (1 + 0.04 * i), [1, 0.9, 0.8, 0.6, 0.4, 0.3], [0.4, 0.35, 0.3, 0.2, 0.15, 0.1], 0.6, phase0=False, seed=i)
    x = np.zeros(n(s), np.float32)
    t = 0.2
    while t < 3.2:  # stick and slip, slower as it settles
        add(x, creak, n(t), rng.uniform(0.3, 1.0) * math.sin(math.pi * t / 3.4))
        t += rng.uniform(0.02, 0.06) * (1 + t * 0.8)
    hide = lowpass(synth.noise(s, seed=i, color=-1.0), 420) * curve([(0, 0), (1.2, 1), (2.4, 0.5), (s, 0)], n(s), 0.2)
    return echo(saturate(x * 0.5 + hide * 2.0, 5), "vast", -8, 6.5)


@sound("watcher_wake", 1, peak=-1.0, db=6.0, tail=1.5, pitch=0.0, reach=3000.0, size=400.0, bus="Creatures", caption="caption.ear_wakes")
def _(i, rng):
    """'It did not get up. It did not need to. It told the others.' One note, too low, and the Land answers."""
    s = 8.0
    t = tt(s)
    f = curve([(0, 24), (1.0, 34), (4, 32.7), (s, 27.5)], n(s), 0.4)
    ph = 2 * math.pi * np.cumsum(f) / SR
    horn = sum(np.sin(k * ph + 0.6 * np.sin(ph * 0.5)) / k**0.75 for k in range(1, 26)).astype(np.float32)
    horn = synth.sweep_filter(horn, curve([(0, 130), (1.4, 820), (4, 420), (s, 110)], n(s), 0.2), 1.4, "low")
    e = curve([(0, 0), (0.7, 0.7), (1.6, 1), (4.5, 0.8), (s, 0)], n(s), 0.2)
    x = saturate(horn * e * 0.7, 8)
    out = echo(x, "vast", -5, 13)
    for k in range(4):
        add(out, lowpass(_howl(k, rng), 800, 1), n(5.2 + 1.1 * k), 0.12)
    return out


# --- the Great Laughter -------------------------------------------------------------------


@sound("great_laughter", 3, db=0.0, tail=2.0, pitch=0.02, reach=4000.0, size=600.0, bus="Creatures", caption="caption.laughter")
def _(i, rng):
    """Out of the East. A man's laugh, with everything human let out of it."""
    src = ((405613, 0.3, 4.6), (400503, 0.0, 4.4), (389640, 0.3, 4.4))[i]
    # Slow enough to be a landscape, quick enough that it is still plainly laughing.
    a = unit(slow(src[0], 0.46, src[1], src[2]))
    b = unit(slow(src[0], 0.36, src[1], src[2]))
    x = np.zeros(max(len(a), len(b)) + n(1.0), np.float32)
    add(x, a, 0, 0.8)
    add(x, b, n(0.35), 0.9)
    x = lowpass(throat(x, 1.8, 0.5), 1300, 1)
    rumble = lowpass(rng.standard_normal(len(x)).astype(np.float32), 55) * follow(x, 120).astype(np.float32) * 9
    y = saturate(x + rumble, 5)
    return fade(echo(y, "vast", -10, len(y) / SR + 6), 0.3, 2.5)


# --- the sleeper in the dark Pyramid --------------------------------------------------------


@sound("sleeper_breath", 1, loop=True, db=0.0, pitch=0.0, reach=140.0, size=22.0, bus="Creatures", caption="caption.sleeper")
def _(i, rng):
    """One bar in, one bar out: it breathes in time with the cue `lesser`. The whole building does."""
    x = np.zeros(n(28.8), np.float32)
    for k in range(4):
        for at, lo, hi, g in ((0.0, 70, 380, 0.55), (3.6, 45, 240, 1.2)):
            s = 3.4
            b = bandpass(rng.standard_normal(n(s)).astype(np.float32), lo, hi) * np.sin(np.linspace(0, math.pi, n(s))).astype(np.float32) ** 1.6
            purr = 1 + 0.6 * np.sin(2 * math.pi * 13 * tt(s) + 1.5 * np.sin(2 * math.pi * 0.7 * tt(s))) * (at > 0)
            add(x, b * purr.astype(np.float32), n(k * 7.2 + at), g)
    y = space.reverb(np.concatenate([x, x]), "hollow", tail=False).mean(axis=1)[len(x) :]
    return x + y * 0.5


@sound("sleeper_stirs", 2, db=2.0, tail=1.0, pitch=0.02, reach=200.0, size=30.0, bus="Creatures")
def _(i, rng):
    x = np.zeros(n(4.0), np.float32)
    add(x, _voice(rng, 2.2, [(0, 30), (0.8, 41), (2.2, 28)], [(0, (220, 430, 900)), (0.9, (330, 600, 1300)), (2.2, (210, 400, 900))], 0.6, 0.3) * env_ad(n(2.2), 0.5, 2.0), 0, 1.0)
    add(x, unit(slow(400997, 0.7, 1.0 + 2 * i, 2.6 + 2 * i)), n(0.6), 0.6)
    add(x, crumbs(rng, 2.0, 160, 900, 5000, 0.8), n(0.8), 0.5)
    return echo(x, "hollow", -7, 5.5)
