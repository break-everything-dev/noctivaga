"""The Diskos: a blade that spins, roars and shines, and is fond of its owner."""

from __future__ import annotations

import math

import numpy as np

from lib import space, synth
from lib.core import SR, add, bandpass, curve, db, env_ad, fade, highpass, lowpass, n, saturate, seeded, tt

from . import sound
from .sources import clip, pick, repitch

SPIN = 26.0  # turns a second at full speed
CURRENT = 110.0  # the Earth-Current hums on the same A as everything else


def rotor(seconds, speed, power, seed=0):
    """speed and power are curves 0..1. Electric hum, a singing rim, and air chopped by the blade."""
    m = n(seconds)
    rng = seeded("rotor", seed)
    speed, power = np.broadcast_to(speed, m), np.broadcast_to(power, m)
    turn = 2 * math.pi * np.cumsum(SPIN * speed) / SR
    near = 0.5 + 0.5 * np.sin(turn)  # each turn brings the edge past the ear
    dop = 1 + 0.012 * np.cos(turn) * speed
    ph = 2 * math.pi * np.cumsum(CURRENT * (0.25 + 0.75 * speed) * dop) / SR
    hum = sum(np.sin(k * ph + 0.7 * k) * g for k, g in ((1, 1.0), (2, 0.55), (3, 0.5), (4, 0.18), (5, 0.26), (7, 0.14), (9, 0.08), (12, 0.05)))
    rim = np.zeros(m)
    for r, g in ((8, 1.0), (13.03, 0.7), (18.1, 0.5), (24.2, 0.35), (33.4, 0.2)):
        rim += g * np.sin(r * ph * 1.0 + rng.uniform(0, 6.28)) * (0.55 + 0.45 * np.sin(turn + r))
    air = rng.standard_normal(m).astype(np.float32)
    air = bandpass(air, 500, 5200) * (0.25 + 0.75 * near**3)
    low = lowpass(rng.standard_normal(m).astype(np.float32), 180) * (0.4 + 0.6 * near)
    y = hum * 0.26 * power + rim * 0.035 * speed**2 * power + air * 0.22 * speed**1.5 * power + low * 1.1 * speed * power
    return saturate(y.astype(np.float32), 5)


@sound("diskos_hum", 1, peak=-6.0, loop=True, db=-9.0, pitch=0.0, reach=60.0, size=5.0)
def _(i, rng):
    # 4 s holds a whole number of turns and of cycles of the hum; the noise is folded at the seam.
    x = rotor(4.75, 1.0, 1.0)
    y = x[: n(4)].copy()
    k = n(0.75)
    w = np.sin(np.linspace(0, math.pi / 2, k)).astype(np.float32)
    c = np.cos(np.linspace(0, math.pi / 2, k)).astype(np.float32)
    # The tonal part is in phase at the seam, so fold linearly to keep its level.
    y[:k] = x[:k] * w**2 + x[n(4) : n(4) + k] * c**2
    return y


@sound("diskos_wake", 1, tail=0.5, db=-4.0, pitch=0.0, reach=50.0, caption="caption.diskos_wakes")
def _(i, rng):
    """It wakes as if it had been waiting by the door: a cough of current, a purr, a ring."""
    s = 3.4
    x = rotor(s, curve([(0, 0), (0.3, 0.15), (0.7, 0.08), (1.3, 0.5), (2.0, 0.42), (s, 0)], n(s), 0.1), curve([(0, 0), (0.05, 0.8), (0.5, 0.3), (1.2, 0.9), (2.2, 0.6), (s, 0)], n(s), 0.03), 1)
    ring = synth.modal([880, 1433, 2212, 3170, 4400], [1, 0.8, 0.5, 0.35, 0.2], [2.6, 2.0, 1.5, 1.0, 0.7], s) * 0.09
    y = x + np.concatenate([np.zeros(n(0.95), np.float32), ring[: -n(0.95)]])
    return y + space.reverb(y, "tower", tail=False).mean(axis=1) * db(-14)


@sound("diskos_draw", 2, tail=0.3, db=-7.0, reach=25.0)
def _(i, rng):
    x = np.zeros(n(1.1), np.float32)
    scrape = synth.sweep_filter(highpass(rng.standard_normal(n(0.4)).astype(np.float32), 900), curve([(0, 1800), (0.4, 5200)], n(0.4)), 3)
    add(x, fade(scrape, 0.05, 0.12), 0, 0.5)
    add(x, synth.modal([1210, 2480, 3710, 5230], [1, 0.7, 0.4, 0.3], [0.9, 0.6, 0.45, 0.3], 0.8, seed=i), n(0.3), 0.18)
    add(x, pick([386218], i, 0.4), n(0.28), 0.25)
    return x


@sound("diskos_spin_up", 2, tail=0.05, db=-3.0, reach=70.0, caption="caption.diskos_spins")
def _(i, rng):
    s = 1.5
    e = curve([(0, 0.05), (0.25, 0.3), (0.9, 0.92), (1.2, 1), (s, 1)], n(s), 0.08)
    x = rotor(s, e, curve([(0, 0.2), (0.12, 0.9), (0.9, 1.0), (s, 0.0)], n(s), 0.03), 2 + i)
    add(x, synth.modal([660, 1320, 2093, 3520], [1, 0.8, 0.5, 0.3], [0.8, 0.7, 0.5, 0.3], 1.0), n(0.03), 0.09)
    return x


@sound("diskos_spin_down", 2, tail=0.3, db=-6.0, reach=50.0, caption="caption.diskos_dies")
def _(i, rng):
    s = 1.8
    return rotor(s, curve([(0, 0.95), (0.5, 0.5), (1.2, 0.16), (s, 0.0)], n(s), 0.06), curve([(0, 0.9), (0.6, 0.6), (s, 0)], n(s), 0.03), 5 + i)


@sound("diskos_swing", 6, db=-5.0, pitch=0.06, reach=40.0)
def _(i, rng):
    s = 0.62
    at = 0.2 + 0.03 * (i % 3)
    shape = np.exp(-(((tt(s) - at) / 0.085) ** 2)).astype(np.float32)
    # Doppler: it comes round you, and the pitch falls as it passes.
    sweep = curve([(0, 420), (at, 1650), (at + 0.12, 780), (s, 300)], n(s), 0.03)
    air = synth.sweep_filter(rng.standard_normal(n(s)).astype(np.float32), sweep, 1.3) * shape
    add(air, repitch(pick([395264, 395265, 395266], i, 0.5), 0.86), max(0, n(at - 0.16)), 0.55)
    x = rotor(s, curve([(0, 0.8), (at, 1.15), (s, 0.85)], n(s), 0.05), shape * 1.1, 20 + i)
    return air * 1.0 + x * 0.55


def _thud(rng, hz, dur=0.22):
    t = tt(0.5)
    return (np.sin(2 * math.pi * np.cumsum(hz * (1 + 0.9 * np.exp(-t / 0.02))) / SR) * np.exp(-t / dur * 2.2)).astype(np.float32)


@sound("diskos_hit", 5, db=-1.0, pitch=0.06, reach=55.0, size=8.0)
def _(i, rng):
    """Hide and what is under it. Heavy, short, no gore."""
    x = np.zeros(n(0.8), np.float32)
    add(x, _thud(rng, 78 + 8 * i, 0.12), 0, 0.6)
    slap = bandpass(rng.standard_normal(n(0.25)).astype(np.float32), 250, 2600) * env_ad(n(0.25), 0.001, 0.14)
    add(x, slap, 0, 2.6)
    buzz = rotor(0.35, 1.0, env_ad(n(0.35), 0.002, 0.3), 40 + i)
    add(x, highpass(buzz, 500), n(0.004), 0.9)
    add(x, synth.modal([980 + 60 * i, 2210, 3480], [1, 0.6, 0.4], [0.25, 0.18, 0.12], 0.4), 0, 0.12)
    return saturate(x, 6)


@sound("diskos_hit_stone", 4, db=-2.0, reach=55.0, size=8.0)
def _(i, rng):
    x = np.zeros(n(0.9), np.float32)
    add(x, _thud(rng, 120), 0, 0.5)
    add(x, synth.modal(np.array([820, 1530, 2590, 4120, 6050]) * (1 + 0.05 * i), [1, 0.8, 0.7, 0.5, 0.3], [0.12, 0.09, 0.08, 0.06, 0.04], 0.3), 0, 0.35)
    sparks = highpass(rng.standard_normal(n(0.5)).astype(np.float32), 4500) * (rng.random(n(0.5)) > 0.992) * env_ad(n(0.5), 0.003, 0.45)
    add(x, sparks, n(0.01), 0.8)
    add(x, rotor(0.3, 1.0, env_ad(n(0.3), 0.002, 0.25), 60 + i), 0, 0.5)
    return x


@sound("diskos_hit_metal", 4, db=-3.0, reach=70.0, size=8.0)
def _(i, rng):
    x = np.zeros(n(1.6), np.float32)
    add(x, pick([434339], i, 1.4), 0, 0.5)
    add(x, synth.modal(np.array([530, 1262, 2311, 3610, 5204]) * (1 + 0.06 * i), [1, 0.7, 0.6, 0.4, 0.3], [1.1, 0.8, 0.6, 0.4, 0.3], 1.5, seed=i), 0, 0.2)
    add(x, rotor(0.3, 1.0, env_ad(n(0.3), 0.002, 0.25), 70 + i), 0, 0.5)
    return x


@sound("diskos_gather", 1, tail=0.1, db=-4.0, pitch=0.0, reach=50.0)
def _(i, rng):
    """Held strike: the current climbs into the blade."""
    s = 1.1
    e = curve([(0, 0.85), (0.9, 1.5), (s, 1.62)], n(s), 0.05)
    x = rotor(s, e, curve([(0, 0.3), (0.95, 1.2), (s, 1.3)], n(s), 0.03), 80)
    rise = synth.sweep_filter(rng.standard_normal(n(s)).astype(np.float32), curve([(0, 500), (s, 6500)], n(s)), 7) * curve([(0, 0), (s, 0.8)], n(s)) ** 2
    return x + rise


@sound("diskos_roar", 2, peak=-1.0, tail=0.6, db=3.0, pitch=0.02, reach=220.0, size=18.0)
def _(i, rng):
    """All of it at once. Brass and thunder; a pack breaks on it, a giant staggers."""
    s = 2.6
    amp = curve([(0, 0), (0.015, 1.0), (0.5, 0.85), (1.1, 0.4), (s, 0)], n(s), 0.01)
    x = rotor(s, curve([(0, 1.7), (0.4, 1.35), (s, 0.5)], n(s), 0.05), amp * 1.6, 90 + i)
    ph = 2 * math.pi * np.cumsum(curve([(0, 74), (0.12, 58), (0.7, 55), (s, 41)], n(s), 0.03)) / SR
    growl = sum(np.sin(k * ph + 1.3 * np.sin(ph / 2)) / k**0.8 for k in range(1, 22)).astype(np.float32)
    growl = synth.sweep_filter(growl, curve([(0, 600), (0.1, 2100), (0.9, 750), (s, 260)], n(s), 0.03), 1.1, "low")
    boom = lowpass(rng.standard_normal(n(s)).astype(np.float32), 95) * amp * 3
    lion = repitch(clip(410343)[: n(4)], 0.8)
    y = x * 0.6 + growl * amp * 0.5 + boom
    add(y, fade(lion[: n(2)], 0.02, 0.8), 0, 0.5)
    y = saturate(y, 9)
    return y + space.reverb(y, "vast", tail=False).mean(axis=1) * db(-9)


@sound("diskos_spent", 1, tail=0.4, db=-5.0, pitch=0.0, reach=40.0)
def _(i, rng):
    s = 1.9
    flick = 0.5 + 0.5 * np.sign(np.sin(2 * math.pi * np.cumsum(curve([(0, 17), (s, 4)], n(s))) / SR))
    x = rotor(s, curve([(0, 0.7), (0.7, 0.3), (s, 0.02)], n(s), 0.06), curve([(0, 0.9), (1.0, 0.5), (s, 0)], n(s)) * lowpass(flick.astype(np.float32), 90), 95)
    add(x, synth.modal([220, 447], [1, 0.4], [0.5, 0.3], 0.6), n(1.25), 0.12)
    return x
