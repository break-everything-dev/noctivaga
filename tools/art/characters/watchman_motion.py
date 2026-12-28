"""Clips of the Watchmen and of the youth."""

from __future__ import annotations

import numpy as np

from lib.clips import FPS
from lib.stage import Stage, gait, wave

from .wanderer_motion import Moves

SHUT = 47.0


class Watch(Moves):
    def shoulder(self, stage, bob=.9):
        """The Diskos sloped on the right shoulder, as on the march."""
        chest = stage.position("spine_top")
        move = (chest - chest.mean(0)) * bob
        stage.grasp("r", np.array([-.225, 1.10, .20]) + move, (-.16, .88, -.42), palm=(.9, 0, .5), slide=.24, elbow=(-.5, -1, -.6))
        return stage.fingers("r", 1.0)


def make(model, m2m, only=None):
    m = Watch(model.skel, m2m, cloak=False)
    lib = m.lib
    n = 150
    s = Stage(lib("idle-subtle", True).retime(n / FPS)).spine(pitch=1 + .8 * wave(n, 1), level_head=1).head(yaw=3 * wave(n, 1, .2)).fingers("l", .5)
    m.add("idle", m.plant(s, (-.33, .17)))

    # Salute with the Diskos reversed: brought up, turned head down, and held. The end pose can be frozen.
    s = m.salute()
    m.add("salute_reversed", Stage(s.clip.cut(0, 1.6)))

    body, v = gait(lib("walk-formal", True), 1.0, scale=1.22, narrow=.9)
    m.add("march", m.shoulder(Stage(body).fingers("l", .6)), v)
    body, v = gait(lib("polearm-run", True), .70, scale=1.12, narrow=.85)
    m.add("run", m.carry(Stage(body).spine(pitch=5, level_head=.9).fingers("l", .8), 1.02, .10, .32, 24, yaw=6, swing=.7), v)
    m.fighting()
    m.clips["strike"] = m.clips["strike_1"]
    m.windows = {"strike": m.windows["strike_1"]}
    names = ("idle", "salute_reversed", "march", "run", "strike")
    return {k: m.clips[k] for k in names if not only or k in only}, m.speeds, m.windows


def make_youth(model, m2m, only=None):
    m = Watch(model.skel, m2m, cloak=False)
    lib = m.lib

    def lids(stage, closed):
        for side in "lr":
            stage.clip = stage.clip.turn(f"eyelid_{side}", SHUT * np.asarray(closed, float), space="local")
        return stage

    # Walking in his sleep: even, soundless, hands open, chin lifted towards the door.
    body, v = gait(lib("walk-relaxed", True), 1.267, scale=1.06)
    n = len(body)
    s = Stage(body)
    s.spine(pitch=-3).head(pitch=-9, roll=3 * wave(n, 1), yaw=2 * wave(n, 1, .3))
    chest = s.position("spine_top")
    for side, k in (("l", 1), ("r", -1)):
        s.grasp(side, chest + (k * .25, -.56, .10) + np.stack([0 * wave(n, 1), 0 * wave(n, 1), .025 * wave(n, 1, .25 if k > 0 else .75)], 1), (-k * .1, -.45, .9), palm=(-k * .5, -.1, 1.0),
                elbow=(k * .6, -.4, -1.0)).fingers(side, .16, spread=.5)
    m.add("trance_walk", lids(s, .42), v)

    s = m.stand(3.0)
    t = s.curve
    k = t([(0, 0), (.25, 1), (1.6, .8), (2.4, 0), (3.0, 0)])
    s.hips(y=t([(0, 0), (.35, -.10), (.9, -.05), (3.0, 0)]), z=t([(0, 0), (.35, -.10), (3.0, 0)]))
    s.spine(pitch=t([(0, -3), (.3, 18), (1.3, 14), (2.2, 2), (3.0, 1)]), roll=5 * k).head(pitch=t([(0, -9), (.3, 14), (1.4, 10), (2.0, -4), (3.0, 0)]), yaw=t([(0, 0), (1.5, 0), (1.9, 26), (2.4, -20), (3.0, 0)]))
    s.grasp("l", s.position("head") + (.055, .115, .125), (-.9, .3, .1), palm=(0, -.1, -1.0), weight=k, elbow=(1, -.4, .3)).fingers("l", .25)
    s.fingers("r", .3)
    m.add("wake", lids(s, t([(0, .42), (.2, 1), (.5, 1), (.75, .1), (1.0, .9), (1.3, 0), (3.0, 0)])))

    body, v = gait(lib("polearm-run", True).blend(lib("sprint", True), .4), .667, scale=1.05)
    m.add("run", lids(Stage(body).spine(pitch=6, level_head=.9).fingers("l", .6).fingers("r", .6), 0), v)
    return {k: c for k, c in m.clips.items() if not only or k in only}, m.speeds, {}
