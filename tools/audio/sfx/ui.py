"""The interface: metal and paper, very quiet."""

from __future__ import annotations

import numpy as np

from lib import synth
from lib.core import SR, add, bandpass, curve, env_ad, highpass, lowpass, n, tt

from . import sound
from .foley import clack, thump

UI = dict(bus="UI", pitch=0.02)


def tick(rng, f, d=0.03):
    return synth.modal([f, f * 2.76, f * 5.4], [1, 0.4, 0.15], [d * 2, d, d * 0.6], 0.15)


def page(rng, seconds, lo=1200, hi=6500):
    e = np.sin(np.linspace(0, np.pi, n(seconds))).astype(np.float32) ** 1.5
    return bandpass(rng.standard_normal(n(seconds)).astype(np.float32), lo, hi, 1) * e


@sound("ui_move", 3, peak=-12.0, db=-16.0, **UI)
def _(i, rng):
    return tick(rng, 1320 + 25 * i, 0.018) * 0.5 + np.pad(page(rng, 0.05), (0, n(0.15) - n(0.05))) * 0.15


@sound("ui_accept", 2, peak=-9.0, db=-13.0, tail=0.2, **UI)
def _(i, rng):
    """The light beat and the heavy one: da DOOM, on a desk."""
    x = np.zeros(n(0.9), np.float32)
    add(x, tick(rng, 659.3, 0.05), 0, 0.4)
    add(x, synth.modal([440, 880, 1322], [1, 0.4, 0.2], [0.6, 0.4, 0.25], 0.8), n(0.09), 0.5)
    add(x, thump(110, 0.05), n(0.09), 0.5)
    return x


@sound("ui_back", 2, peak=-11.0, db=-15.0, tail=0.15, **UI)
def _(i, rng):
    x = np.zeros(n(0.4), np.float32)
    add(x, page(rng, 0.14, 900, 4800), 0, 0.5)
    add(x, tick(rng, 440, 0.04), n(0.1), 0.35)
    return x


@sound("ui_adjust", 3, peak=-13.0, db=-17.0, **UI)
def _(i, rng):
    return tick(rng, 1980 + 40 * i, 0.012)


@sound("ui_refuse", 1, peak=-10.0, db=-14.0, tail=0.1, **UI)
def _(i, rng):
    x = np.zeros(n(0.4), np.float32)
    for k in (0.0, 0.11):
        add(x, lowpass(clack(rng, 300), 900), n(k), 0.6)
        add(x, thump(92, 0.04), n(k), 0.4)
    return x


@sound("ui_open", 1, peak=-10.0, db=-14.0, tail=0.3, **UI)
def _(i, rng):
    x = np.zeros(n(1.0), np.float32)
    add(x, page(rng, 0.32), 0, 0.45)
    add(x, synth.modal([329.6, 659.3], [1, 0.4], [0.7, 0.5], 0.9), n(0.08), 0.25)
    return x


@sound("ui_close", 1, peak=-11.0, db=-15.0, tail=0.2, **UI)
def _(i, rng):
    x = np.zeros(n(0.6), np.float32)
    add(x, page(rng, 0.22, 700, 4200), 0, 0.5)
    add(x, thump(120, 0.03), n(0.2), 0.4)
    return x


@sound("ui_page", 3, peak=-11.0, db=-15.0, tail=0.1, **UI)
def _(i, rng):
    return page(rng, 0.28 + 0.05 * i, 800, 7000)


@sound("record_unlocked", 1, peak=-8.0, db=-13.0, tail=0.6, bus="UI", pitch=0.0)
def _(i, rng):
    """A line being added to a very long book."""
    x = np.zeros(n(2.4), np.float32)
    add(x, page(rng, 0.4), 0, 0.3)
    for k, f in enumerate((440.0, 493.88, 659.26)):
        add(x, synth.modal([f, 2 * f, 3 * f], [1, 0.3, 0.12], [1.5, 1.0, 0.6], 1.8), n(0.25 + 0.15 * k), 0.22)
    return x


@sound("checkpoint", 1, peak=-10.0, db=-15.0, tail=0.8, bus="UI", pitch=0.0)
def _(i, rng):
    return synth.modal([220, 329.63, 440, 659.26], [1, 0.7, 0.5, 0.25], [2.0, 1.7, 1.3, 0.9], 2.6) * curve([(0, 0), (0.08, 1), (2.6, 1)], n(2.6)) * 0.4


@sound("guide_pulse", 2, peak=-10.0, db=-14.0, tail=0.4, bus="UI", pitch=0.0)
def _(i, rng):
    """The compass leans, like somebody listening."""
    s = 1.3
    x = synth.sweep_filter(rng.standard_normal(n(s)).astype(np.float32), curve([(0, 500), (0.5, 1300), (s, 900)], n(s)), 14) * env_ad(n(s), 0.25, 1.0)
    return x * 0.5 + synth.modal([659.26, 1318.5], [1, 0.3], [0.9, 0.6], s) * 0.2


@sound("destroyed", 1, peak=-2.0, db=0.0, tail=1.5, bus="Voice", pitch=0.0)
def _(i, rng):
    """The teller has told it wrong. The story is drawn back, like a breath, and shut."""
    s = 2.2
    back = synth.modal([110, 164.8, 220, 331, 442], [1, 0.8, 0.6, 0.4, 0.3], [1.6, 1.4, 1.1, 0.9, 0.7], 1.5)[::-1]
    x = np.zeros(n(s + 1.5), np.float32)
    add(x, back, 0, 0.5)
    add(x, synth.sweep_filter(rng.standard_normal(n(1.5)).astype(np.float32), curve([(0, 200), (1.5, 1500)], n(1.5)), 2) * curve([(0, 0), (1.45, 1), (1.5, 0)], n(1.5)) ** 2, 0, 0.35)
    add(x, thump(55, 0.35, 1.6, 0.4), n(1.5), 1.0)
    return x


@sound("title_struck", 1, peak=-2.0, db=-2.0, tail=2.0, bus="Music", pitch=0.0)
def _(i, rng):
    """When the name of the game appears."""
    from .word import beat

    x = np.pad(beat("heavy", 0), (0, n(3)))
    return x + np.pad(synth.modal([440, 659.3, 880, 1318.5], [0.5, 0.4, 0.3, 0.2], [3.5, 3.0, 2.4, 1.8], 5.0), (0, max(0, len(x) - n(5.0))))[: len(x)] * 0.14
