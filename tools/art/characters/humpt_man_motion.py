"""Clips of the Humpt Man: everything low, sudden and heavy; the knuckles near the ground."""

from __future__ import annotations

import numpy as np

from lib.clips import FPS, ClipLibrary
from lib.human_rig import NAMES, source
from lib.stage import Stage, gait, wave

STAFF = False
VIEW = dict(cell=(170, 170), scale=74, center_y=.85)


class Brute(Stage):
    def stoop(self, bend=30.0, arms=34.0, spread=8.0):
        """Fold the trunk forwards, keep the eyes ahead and let the arms hang from the new angle."""
        bend = np.asarray(bend, float)
        self.spine(pitch=bend, share=(.30, .34, .36)).head(pitch=-bend * .72)
        for side, k in (("l", 1), ("r", -1)):
            self.clip = self.clip.turn(f"upperarm_{side}", x=-np.asarray(arms, float), z=k * np.asarray(spread, float))
        return self

    def claws(self, side, open_=.55):
        """Half-closed hands that never quite relax."""
        return self.fingers(side, .30 + .35 * (1 - np.asarray(open_, float)), thumb=.2, spread=1.4)

    def both_claws(self, open_=.55):
        return self.claws("l", open_).claws("r", open_)


def make(model, m2m, only=None):
    skel = model.skel
    lib = ClipLibrary(m2m / "human/animations", skel, source(m2m), NAMES)
    clips, speeds, windows = {}, {}, {}
    still = lib("idle-subtle").hold(0, .1, False)
    hold = lambda seconds, loop=False: Brute.stand(skel, seconds, loop, still)

    def crouched(stage, drop=.14, wide=.07):
        """Bent knees, feet apart."""
        len(stage)
        for side, k in (("l", 1), ("r", -1)):
            stage.step(side, [(0, (k * wide, 0, .05 * k))], [(0, (k * 16, 0))])

        return stage.hips(y=-np.asarray(drop, float))

    n = 96
    s = crouched(hold(n / FPS, True), .13 + .012 * wave(n, 2))
    s.hips(x=.03 * wave(n, 1), roll=3 * wave(n, 1)).stoop(31 + 3 * wave(n, 2, .1), 36).head(yaw=20 * wave(n, 1, .2), roll=6 * wave(n, 1, .45))
    clips["idle"] = s.both_claws(.5 + .2 * wave(n, 1)).clip

    body, v = gait(lib("walk-stealth", True).blend(lib("walk", True), .45), 1.0, scale=1.25, lift=1.2)
    n = len(body)
    s = Brute(body).hips(y=-.03, roll=5 * wave(n, 1, .05)).stoop(16, 20).spine(roll=-4 * wave(n, 1), yaw=6 * wave(n, 1, .25)).head(yaw=8 * wave(n, 1, .5))
    clips["walk"], speeds["walk"] = s.both_claws().clip, v

    body, v = gait(lib("zombie-run", True).blend(lib("sprint", True), .35), .60, scale=1.0)
    n = len(body)
    s = Brute(body).stoop(24, 26, 14).spine(roll=7 * wave(n, 1), level_head=.6)
    clips["run"], speeds["run"] = s.both_claws(.8).clip, v

    # Nose up, then down to the ground on one fist.
    s = crouched(hold(2.8))
    t = np.arange(len(s)) / FPS
    k = s.curve([(0, 0), (.9, 0), (1.35, 1), (2.2, 1), (2.8, 0)])
    up = s.curve([(0, 0), (.3, 1), (.9, 1), (1.3, 0), (2.8, 0)])
    s.hips(y=-.30 * k, z=-.05 * k).stoop(31 + 22 * k - 9 * up, 36 + 18 * k)
    s.head(pitch=-16 * up + 16 * k + 3 * np.sin(t * 24) * np.maximum(up, k), yaw=22 * np.sin(t * 2.4))
    ground = np.array([-.30, .07, .52])
    s.grasp("r", ground, (.55, .1, .85), palm=(0, -1, 0), weight=k, elbow=(-1, .3, -.3))
    clips["sniff"] = s.both_claws(.4).clip

    # A stone, from behind the ear, with the whole back in it.
    s = Brute(lib("overhandthrow").cut(.10, 1.45).retime(1.5, warp=lambda u: np.interp(u, [0, .42, .60, 1], [0, .36, .55, 1])))
    s.stoop(s.curve([(0, 28), (.5, 10), (.80, 22), (1.5, 28)]), 14)
    clips["throw"] = s.claws("l", .8).fingers("r", s.curve([(0, .55), (.72, .55), (.80, .05), (1.5, .4)]), spread=1.4).clip
    windows["throw"] = [.76, .80]

    # The blow: right arm flung round from far behind, 0.7 s of warning.
    s = crouched(hold(1.5), 0.0)
    c = s.curve
    s.hips(y=c([(0, -.13), (.6, -.24), (.78, -.16), (1.5, -.13)]), z=c([(0, 0), (.6, -.12), (.80, .24), (1.5, .02)]), yaw=c([(0, 0), (.6, -28), (.82, 26), (1.0, 30), (1.5, 0)]))
    s.stoop(c([(0, 31), (.6, 24), (.80, 42), (1.5, 31)]), 34).spine(yaw=c([(0, 0), (.6, -34), (.82, 34), (1.0, 40), (1.5, 0)]), level_head=.9)
    chest = s.position("spine_top")
    way = c([(0, (-.50, -.62, .30)), (.35, (-.80, -.05, -.10)), (.62, (-.72, .22, -.52)), (.72, (-.80, .06, .34)), (.80, (-.14, -.20, .92)), (.90, (.52, -.38, .60)), (1.5, (-.50, -.62, .30))])
    s.grasp("r", chest + way, c([(0, (.3, .2, 1)), (.62, (-.3, 1, -.2)), (.80, (-.2, 1, .2)), (1.0, (0, 1, .1)), (1.5, (.3, .2, 1))]),
            palm=c([(0, (1, 0, 0)), (.62, (.3, 0, 1)), (.74, (.7, 0, .7)), (.82, (1, 0, -.4)), (1.5, (1, 0, 0))]), elbow=(-.8, .4, -.8))
    clips["swing"] = s.claws("l", .9).claws("r", 1.0).clip
    windows["swing"] = [.70, .88]

    # Light: the forearms go up before the eyes, he turns his shoulder and gives ground.
    s = crouched(hold(1.1))
    c = s.curve
    w = c([(0, 0), (.16, 1), (.75, 1), (1.1, 0)])
    s.hips(y=-.10 * w, z=-.16 * w, yaw=-20 * w).stoop(31 + 6 * w, 36).spine(yaw=-26 * w).head(yaw=-30 * w, pitch=22 * w)
    face = s.position("head")
    s.grasp("l", face + (.02, .12, .30), (-.8, .6, 0), palm=(0, .1, 1), weight=w, elbow=(1, -.5, .2))
    s.grasp("r", face + (-.12, .20, .24), (.8, .6, 0), palm=(0, .1, 1), weight=w * .9, elbow=(-1, -.2, .2))
    clips["flinch_light"] = s.both_claws(1.0).clip

    s = crouched(hold(.55))
    c = s.curve
    s.hips(y=c([(0, 0), (.1, -.10), (.55, 0)]), z=c([(0, 0), (.1, -.16), (.55, 0)]), roll=c([(0, 0), (.1, -9), (.55, 0)]))
    s.stoop(c([(0, 31), (.1, 2), (.28, 44), (.55, 31)]), 34).spine(yaw=c([(0, 0), (.1, 30), (.55, 0)])).head(pitch=c([(0, 0), (.08, -26), (.25, 14), (.55, 0)]))
    clips["hurt"] = s.both_claws(1.0).clip

    s = Brute(lib("death-b").retime(1.9))
    s.stoop(s.curve([(0, 30), (.5, 24), (1.2, 8), (1.9, 6)]), s.curve([(0, 34), (.7, 16), (1.9, 0)]))
    clips["die"] = s.both_claws(.7).clip

    n = 90
    s = Brute(lib("crouch-idle", True).retime(n / FPS))
    s.hips(y=-.03).stoop(20 + 2 * wave(n, 1), 26).head(yaw=14 * wave(n, 1, .2), pitch=-6)
    for side, k in (("l", 1), ("r", -1)):
        s.grasp(side, (k * .30, .075, .42), (-k * .6, .1, .8), palm=(0, -1, 0), elbow=(k, .3, -.2))
    clips["crouch_hide"] = s.both_claws(.4).clip

    touch = {f"{bone}_{side}": r for side in "lr" for bone, r in (("ball", .018), ("foot", .085), ("wrist", .055), ("middle_03", .02))}
    touch.update(pelvis=.15, head=.05, spine_top=.12)
    clips = {k: Brute(c).above_ground(touch).clip for k, c in clips.items() if not only or k in only}
    return clips, {k: round(float(v), 3) for k, v in speeds.items()}, windows
