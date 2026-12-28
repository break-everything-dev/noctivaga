"""Clips of the giant: every step is a fall that is caught late."""

from __future__ import annotations

import numpy as np

from lib.clips import FPS, ClipLibrary
from lib.human_rig import NAMES, source
from lib.stage import Stage, gait, wave

from .giant import SCALE

STAFF = False
VIEW = dict(cell=(180, 200), scale=25, center_y=3.0)


class Hulk(Stage):
    def slump(self, bend=20.0, heavy=26.0):
        """Bent towards the great arm, which drags; the small one is held in front."""
        self.spine(pitch=bend, roll=-7, share=(.3, .35, .35)).head(pitch=-np.asarray(bend, float) * .75, roll=9)
        self.clip = self.clip.turn("upperarm_l", x=-np.asarray(heavy, float), z=9).turn("upperarm_r", x=-np.asarray(bend, float) - 16, z=-8).turn("lowerarm_r", x=-26)
        return self

    def hands(self, left=.42, right=.55):
        return self.fingers("l", left, thumb=.2, spread=.6).fingers("r", right)


def make(model, m2m, only=None):
    skel = model.skel
    lib = ClipLibrary(m2m / "human/animations", skel, source(m2m), NAMES)
    still = lib("idle-subtle").hold(0, .1, False)
    clips, speeds, windows = {}, {}, {}
    hold = lambda seconds, loop=False: Hulk.stand(skel, seconds, loop, still)
    m = SCALE           # metres on his body per metre on a man's

    def planted(stage, wide=.09, drop=.06):
        for side, k in (("l", 1), ("r", -1)):
            stage.step(side, [(0, (k * wide * m, 0, .04 * k * m))], [(0, (k * 20, 0))])
        return stage.hips(y=-drop * m)

    n = 156
    s = planted(hold(n / FPS, True)).hips(x=.035 * m * wave(n, 1), roll=2.5 * wave(n, 1), y=.008 * m * wave(n, 2))
    s.slump(20 + 2.5 * wave(n, 2, .1), 25 + 3 * wave(n, 1)).head(yaw=9 * wave(n, 1, .3))
    clips["idle"] = s.hands(.42 + .1 * wave(n, 1)).clip

    body, v = gait(lib("walk-large", True), 1.6, scale=1.32, lift=1.15, height=.07)
    n = len(body)
    s = Hulk(body).hips(roll=4 * wave(n, 1, .02), x=.02 * m * wave(n, 1)).slump(16 + 3 * wave(n, 2, .15), 20 + 7 * wave(n, 1, .25))
    clips["walk"], speeds["walk"] = s.hands().clip, v

    # He stoops and looks under things.
    s = planted(hold(3.6))
    c = s.curve
    k = c([(0, 0), (.9, 1), (2.8, 1), (3.6, 0)])
    s.hips(y=-.11 * m * k, z=-.07 * m * k).slump(20 + 26 * k, 25 + 24 * k)
    s.spine(yaw=c([(0, 0), (.9, 14), (1.7, 16), (2.4, -18), (2.8, -16), (3.6, 0)])).head(yaw=c([(0, 0), (.9, 18), (1.7, 26), (2.4, -26), (3.6, 0)]), pitch=9 * k)
    clips["look"] = s.hands(.42 - .2 * k).clip

    # The great arm comes round from behind, low. 1.3 s of warning, 0.28 s of blow.
    s = planted(hold(3.05), drop=0)
    c = s.curve
    s.hips(y=m * c([(0, -.06), (1.1, -.12), (1.5, -.13), (3.05, -.06)]), yaw=c([(0, 0), (1.05, 34), (1.25, 36), (1.62, -26), (2.0, -30), (3.05, 0)]), z=m * c([(0, 0), (1.1, -.05), (1.55, .10), (3.05, 0)]))
    s.slump(c([(0, 20), (1.1, 12), (1.5, 36), (2.0, 38), (3.05, 20)]), 25).spine(yaw=c([(0, 0), (1.1, 34), (1.28, 36), (1.60, -36), (2.05, -44), (3.05, 0)]), level_head=.95)
    chest = s.position("spine_top")
    way = m * c([(0, (.42, -.78, .20)), (.6, (.78, -.40, -.05)), (1.1, (.86, -.12, -.52)), (1.28, (.88, -.16, -.55)), (1.40, (.92, -.42, .30)), (1.49, (.30, -.58, .95)), (1.62, (-.45, -.42, .85)),
                 (2.05, (-.60, -.35, .55)), (3.05, (.42, -.78, .20))])
    s.grasp("l", chest + way, c([(0, (0, .2, 1)), (1.1, (.2, 1, -.1)), (1.5, (.2, 1, .2)), (2.0, (0, 1, .2)), (3.05, (0, .2, 1))]),
            palm=c([(0, (-1, 0, 0)), (1.1, (-.2, 0, 1)), (1.4, (-.7, 0, .7)), (1.6, (-1, 0, -.3)), (3.05, (-1, 0, 0))]), elbow=(.8, .4, -.8))
    clips["swing"] = s.hands(.5).clip
    windows["swing"] = [1.36, 1.62]

    # Struck by the Roar: hands to the face, back two steps, nearly down.
    s = hold(3.2)
    c = s.curve
    s.step("l", [(0, (.09 * m, 0, .04 * m)), (.35, (.09 * m, .10 * m, -.10 * m)), (.6, (.12 * m, 0, -.30 * m)), (2.3, (.12 * m, 0, -.30 * m)), (2.65, (.10 * m, .06 * m, -.1 * m)), (2.95, (.09 * m, 0, .04 * m))],
           [(0, (20, 0)), (.6, (34, 0)), (2.9, (20, 0))])
    s.step("r", [(0, (-.09 * m, 0, -.04 * m)), (.7, (-.09 * m, 0, -.04 * m)), (.95, (-.12 * m, .08 * m, -.2 * m)), (1.2, (-.14 * m, 0, -.38 * m)), (2.0, (-.14 * m, 0, -.38 * m)), (2.3, (-.1 * m, .06 * m, -.2 * m)),
                 (2.6, (-.09 * m, 0, -.04 * m))], [(0, (-20, 0)), (1.2, (-30, 0)), (2.6, (-20, 0))])
    s.hips(y=m * c([(0, -.06), (.3, -.02), (.8, -.15), (1.4, -.24), (2.0, -.18), (3.2, -.06)]), z=m * c([(0, 0), (.4, -.12), (1.2, -.30), (2.0, -.28), (3.2, 0)]), roll=c([(0, 0), (.6, 8), (1.3, -9), (2.2, 4), (3.2, 0)]))
    s.slump(c([(0, 20), (.22, -14), (.8, 4), (1.4, 34), (2.2, 30), (3.2, 20)]), 25).spine(yaw=c([(0, 0), (.3, -18), (1.2, 16), (3.2, 0)]))
    w = c([(0, 0), (.28, 1), (1.7, 1), (2.4, 0), (3.2, 0)])
    face = s.position("head")
    s.grasp("r", face + m * np.array([-.02, .06, .19]), (.9, .4, 0), palm=(0, .1, -1), weight=w, elbow=(-1, -.2, .3))
    s.grasp("l", face + m * np.array([.42, .10, .40]), (-.6, .8, 0), palm=(0, .2, 1), weight=w * .85, elbow=(1, .1, .2))
    clips["stagger"] = s.hands(.2, .35).clip

    # With a load on the great shoulder.
    body, v = gait(lib("walk-carry", True).blend(lib("walk-large", True), .5), 1.8, scale=1.28, height=.07)
    n = len(body)
    s = Hulk(body).slump(24 + 2 * wave(n, 2), 10).spine(roll=-5)
    chest = s.position("spine_top")
    s.grasp("l", chest + m * np.array([.30, .30, .16]), (.2, .2, 1), palm=(.1, -1, .1), elbow=(1, -.4, .6))
    clips["carry_walk"], speeds["carry_walk"] = s.hands(.35).clip, v

    clips = {k: c for k, c in clips.items() if not only or k in only}
    return clips, {k: round(float(v), 3) for k, v in speeds.items()}, windows
