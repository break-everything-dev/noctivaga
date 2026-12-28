"""Every clip of the Wanderer.

Leg work and weight come from Mesh2Motion clips; the staff, the hands, the feet
on the ground and the cloak are put right here. Lengths follow the game's tuning
(data/tuning/player), so that nothing has to be stretched far.

Axes: +Z ahead, +X his left, +Y up. Yaw is positive to his left, pitch forwards.
"""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.clips import FPS, Clip, ClipLibrary
from lib.human_rig import NAMES, source
from lib.secondary import Chains
from lib.stage import Stage, gait, wave

from . import human

FOOT = -.740            # the staff's spike, measured from its origin at the grip
WORD = ((0.0, 1.0), (.90, 1.0), (1.35, .45), (1.80, 1.0))     # beats of the Master-Word and their weight


def capsules(arms=True):
    """The body as the cloak feels it."""
    out = [("pelvis", "spine_top", .165), (("spine_top", (0, -.05, -.02)), ("spine_top", (0, .15, -.02)), .185),
           ("thigh_l", "calf_l", .110), ("thigh_r", "calf_r", .110), ("calf_l", "foot_l", .085), ("calf_r", "foot_r", .085)]
    if arms:
        out += [("upperarm_l", "lowerarm_l", .100), ("lowerarm_l", "wrist_l", .080)]
    return out


class Wardrobe:
    """Adds the cloak and the coat-skirt to a finished body clip."""

    def __init__(self, skel):
        _, pos = skel.rest_global()
        cloak = [[f"cloak_{c}_{k}" for k in (1, 2, 3, 4)] for c in "abcde"]
        # The joints are evenly spaced, so the last bone ends where the one before suggests.
        tips = [2 * pos[skel.index[c[3]]] - pos[skel.index[c[2]]] for c in cloak]
        self.parts = [Chains(skel, cloak, tips, capsules(), stiff=.05, drag=.13, spacing=.30)]
        for side in "lr":
            names, ends = human.skirt_chains(skel, side)
            self.parts.append(Chains(skel, names, ends, capsules(False)[2:], stiff=.10, drag=.13, spacing=.30))

    def __call__(self, clip, travel=(0, 0, 0), **options):
        for chains in self.parts:
            clip = chains.bake(clip, travel, **options)
        return clip


class Moves:
    """Collects clips; each group of clips is one method."""

    def __init__(self, skel, m2m):
        self.skel = skel
        self.lib = ClipLibrary(m2m / "human/animations", skel, source(m2m), NAMES)
        self.dress = Wardrobe(skel)
        self.clips, self.speeds, self.windows = {}, {}, {}
        self.still = self.lib("idle-subtle").hold(0, .1)

    def add(self, name, stage, speed=0.0, direction=(0, 0, 1), **options):
        clip = stage.clip if isinstance(stage, Stage) else stage
        if speed:
            self.speeds[name] = round(float(speed), 3)
        self.clips[name] = self.dress(clip, tuple(np.asarray(direction, float) * speed), **options)

    def stand(self, seconds, loop=False, pose=None):
        return Stage.stand(self.skel, seconds, loop, pose or self.still)

    # -- holding the Diskos -------------------------------------------------
    def carry(self, stage, height, forward, out, tilt, yaw=0.0, swing=.35, bob=.8):
        """In the right hand at his side: the disc ahead, `tilt` degrees above level.

        swing: how much of the clip's own arm movement survives.
        """
        chest, hand = stage.position("spine_top"), stage.position("wrist_r")
        own = (hand - hand.mean(0)) * swing
        centre = np.array([-out, height, forward]) + own + (chest - chest.mean(0)) * bob
        up, side = np.radians(tilt) + own[:, 2] * 1.1, np.radians(yaw)
        axis = np.stack([-np.sin(side) * np.cos(up), np.sin(up), np.cos(side) * np.cos(up)], -1)
        stage.grasp("r", centre, axis, palm=(1, 0, 0), slide=0.0)
        return stage.fingers("r", 1.0)

    def plant(self, stage, at=(-.36, .15), hold=.34, lean=(-.05, .03), weight=1.0):
        """Upright, its foot on the ground, the hand high on the rod."""
        axis = quat.normalize(np.array([lean[0], 1.0, lean[1]]))
        origin = np.array([at[0], 0, at[1]]) - axis * FOOT
        stage.staff(origin, axis, right=hold, palm=(1, 0, .25), weight=weight)
        return stage.fingers("r", 1.0)

    def guard(self, stage, bob=.9):
        """Both hands, the disc up and forward on his left: ready to strike."""
        chest = stage.position("spine_top")
        move = (chest - chest.mean(0)) * bob
        stage.staff(np.array([-.06, 1.06, .34]) + move, (.28, .72, .62), right=.10, left=-.30, palm=(.9, 0, -.35),
                    palm_left=(-.75, 0, .45))
        return stage.fingers("r", 1.0).fingers("l", 1.0)

    def swing(self, stage, keys):
        """Keyed staff: (t, origin, axis, right, left, palm, roll)."""
        pick = lambda k: stage.curve([(row[0], row[k]) for row in keys])
        return stage.staff(pick(1), pick(2), right=pick(3), left=pick(4), palm=pick(5), roll=pick(6)).fingers("r", 1.0).fingers("l", 1.0)

    # -- clips --------------------------------------------------------------
    def standing(self):
        body = Stage(self.lib("idle-subtle", True).retime(4.0))
        body.spine(pitch=2 + 1.2 * wave(120, 1), level_head=.8).head(yaw=5 * wave(120, 1, .2)).fingers("l", .45)
        self.add("idle", self.plant(body))

        n = 72
        body = self.stand(n / FPS, True)
        breath = wave(n, 2)
        body.hips(y=-.045 - .008 * breath, z=-.03, yaw=-6)
        body.spine(pitch=17 + 4 * breath, level_head=.45).head(pitch=6)
        # Leaning on it with both hands.
        axis = quat.normalize(np.array([.12, 1.0, -.10]))
        origin = np.array([-.20, 0, .42]) - axis * FOOT
        body.staff(origin, axis, right=.36, left=.20, palm=(.8, 0, -.6), palm_left=(-.6, 0, -.8))
        self.add("idle_breath", body.fingers("r", 1).fingers("l", 1))

    def walking(self):
        body, v = gait(self.lib("walk", True), .933, scale=1.34, lift=.9, narrow=.85)
        s = Stage(body).spine(pitch=5, level_head=.8).fingers("l", .35)
        self.add("walk", self.carry(s, .93, .10, .295, 34, yaw=6, swing=.30), v)

        body, v = gait(self.lib("polearm-run", True), .733, scale=1.05, narrow=.85)
        s = Stage(body).spine(pitch=6, level_head=.9).fingers("l", .7)
        self.add("jog", self.carry(s, .98, .10, .32, 22, yaw=7, swing=.8), v)

        body, v = gait(self.lib("sprint", True), .633, scale=.74, narrow=.8)
        s = Stage(body).spine(pitch=4, level_head=1.0).fingers("l", .9)
        self.add("sprint", self.carry(s, .97, .06, .33, 10, yaw=8, swing=.45), v, flutter=.22)

        body, v = gait(self.lib("walk-backwards", True), .867, scale=1.65, direction=(0, 0, -1))
        s = Stage(body).spine(yaw=-10, pitch=5, level_head=1.0)
        self.add("walk_back", self.guard(s), v, (0, 0, -1))
        for name, source_, sign in (("strafe_right", self.lib("strafe-left", True), -1), ("strafe_left", self.lib("strafe-left", True).mirror(), 1)):
            body, v = gait(source_, .867, scale=1.0, wide=1.9, direction=(sign, 0, 0))
            s = Stage(body).hips(y=-.02).spine(yaw=-8, pitch=6, level_head=1.0)
            self.add(name, self.guard(s), v, (sign, 0, 0))

        body = Stage(self.lib("crouch-idle", True).retime(3.0)).fingers("l", .4)
        self.add("crouch_idle", self.carry(body, .56, .20, .34, 9, yaw=8, swing=0, bob=1))
        body, v = gait(self.lib("walk-stealth", True), 1.133, scale=1.06)
        self.add("crouch_walk", self.carry(Stage(body).fingers("l", .4), .56, .22, .34, 9, yaw=8, swing=.25, bob=1), v)

        body, v = gait(self.lib("walk-injured", True).blend(self.lib("polearm-run", True), .62), .80, scale=1.05)
        n = len(body)
        s = Stage(body).hips(x=.03 * wave(n, 1), roll=4 * wave(n, 1)).spine(pitch=18 + 5 * wave(n, 2, .1), roll=5 * wave(n, 1, .2), level_head=.5)
        self.add("stumble_run", self.carry(s.fingers("l", .5), .84, .06, .34, -6, yaw=14, swing=.8), v)

    def spinning(self):
        n = 60
        body = self.stand(n / FPS, True)
        body.spine(yaw=-8, pitch=3, level_head=1.0)
        shake = np.stack([.004 * wave(n, 9), .005 * wave(n, 7, .3), .004 * wave(n, 8, .6)], 1)
        body.staff(np.array([-.30, 1.16, .33]) + shake, (-.10, .84, .53), right=.02, palm=(1, 0, .1)).fingers("r", 1).fingers("l", .4)
        self.add("spin_hold", body)

    def fighting(self):
        ready = [(-.06, 1.06, .34), (.28, .72, .62), .10, -.30, (.9, 0, -.35), 0.0]
        left = [(.26, 1.02, .26), (.92, -.10, -.05), .06, -.30, (.05, 0, -1.0), 0.0]

        # 1: a level cut from right to left. Draws back .14, cuts .12, settles .30.
        s = self.stand(.5667)
        s.hips(y=s.curve([(0, -.03), (.13, -.05), (.24, -.08), (.5667, -.03)]), z=s.curve([(0, 0), (.13, -.04), (.25, .10), (.5667, .02)]),
               yaw=s.curve([(0, -5), (.13, -26), (.25, 16), (.36, 22), (.5667, -4)]), keep_feet=False)
        s.step("l", [(0, (0, 0, .10)), (.10, (0, .05, .16)), (.20, (.02, 0, .30)), (.44, (.02, 0, .30)), (.5667, (0, 0, .12))], [(0, (8, 0)), (.5667, (8, 0))])
        s.step("r", [(0, (-.03, 0, -.14))], [(0, (-32, 0)), (.14, (-38, 0)), (.26, (-18, 26)), (.40, (-18, 26)), (.5667, (-32, 0))])
        s.spine(yaw=s.curve([(0, 0), (.13, -38), (.25, 34), (.36, 42), (.5667, 0)]), pitch=s.curve([(0, 6), (.13, 2), (.25, 14), (.5667, 6)]), level_head=.85)
        self.swing(s, [(0, *ready), (.13, (-.40, 1.20, .02), (-.78, .30, -.50), .10, -.28, (-.45, 0, .85), 0.0),
                       (.19, (-.16, 1.18, .40), (-.45, .06, .88), .10, -.28, (.85, 0, .35), 0.0), (.25, (.10, 1.12, .42), (.72, -.04, .66), .08, -.29, (.6, 0, -.75), 0.0),
                       (.36, *left), (.5667, *ready)])
        self.add("strike_1", s, flutter=.2)
        self.windows["strike_1"] = [.14, .27]

        # 2: back again, rising from left to right.
        s = self.stand(.5667)
        s.hips(y=s.curve([(0, -.06), (.12, -.09), (.24, -.05), (.5667, -.03)]), z=s.curve([(0, .02), (.12, 0), (.25, .10), (.5667, .02)]),
               yaw=s.curve([(0, 20), (.12, 26), (.25, -22), (.36, -28), (.5667, -4)]), keep_feet=False)
        s.step("l", [(0, (.02, 0, .30)), (.5667, (0, 0, .12))], [(0, (12, 0)), (.5667, (8, 0))])
        s.step("r", [(0, (-.03, 0, -.14)), (.09, (-.03, .06, .0)), (.20, (-.05, 0, .16)), (.42, (-.05, 0, .16)), (.5667, (-.03, 0, -.10))], [(0, (-18, 10)), (.2, (-26, 0)), (.5667, (-32, 0))])
        s.spine(yaw=s.curve([(0, 30), (.12, 44), (.25, -30), (.36, -40), (.5667, 0)]), pitch=s.curve([(0, 8), (.12, 14), (.25, 2), (.5667, 6)]), level_head=.85)
        self.swing(s, [(0, *left[:5], 150.0), (.12, (.28, .96, .20), (.86, -.42, -.28), .06, -.30, (.1, 0, -1.0), 180.0),
                       (.19, (.10, 1.10, .44), (.42, .02, .90), .08, -.29, (.9, 0, -.4), 180.0), (.25, (-.18, 1.24, .38), (-.62, .38, .68), .10, -.28, (.7, 0, .7), 180.0),
                       (.36, (-.36, 1.32, .12), (-.84, .52, -.12), .10, -.28, (-.1, 0, 1.0), 180.0), (.5667, *ready)])
        self.add("strike_2", s, flutter=.2)
        self.windows["strike_2"] = [.13, .26]

        # 3: over the head and down, with all his weight. Draws back .24, falls .14, settles .46.
        s = self.stand(.8333)
        s.hips(y=s.curve([(0, -.03), (.22, .0), (.38, -.20), (.56, -.18), (.8333, -.03)]), z=s.curve([(0, 0), (.22, -.06), (.38, .24), (.56, .22), (.8333, .03)]),
               yaw=s.curve([(0, -5), (.22, -14), (.38, 8), (.8333, -4)]), pitch=s.curve([(0, 0), (.22, -5), (.38, 12), (.56, 10), (.8333, 0)]), keep_feet=False)
        s.step("l", [(0, (0, 0, .10)), (.14, (0, .14, .20)), (.30, (.02, .06, .52)), (.37, (.02, 0, .56)), (.62, (.02, 0, .56)), (.74, (0, .04, .30)), (.8333, (0, 0, .12))],
               [(0, (8, 0)), (.24, (4, -14)), (.37, (4, 0)), (.8333, (8, 0))])
        s.step("r", [(0, (-.03, 0, -.14))], [(0, (-32, 0)), (.24, (-30, 0)), (.38, (-14, 38)), (.60, (-14, 38)), (.8333, (-32, 0))])
        s.spine(yaw=s.curve([(0, 0), (.22, -16), (.38, 6), (.8333, 0)]), pitch=s.curve([(0, 6), (.22, -20), (.38, 36), (.56, 32), (.8333, 6)]), level_head=.7)
        self.swing(s, [(0, *ready), (.12, (-.12, 1.36, .24), (.02, .96, .10), .12, -.28, (1, 0, 0), -90.0),
                       (.23, (-.08, 1.80, -.02), (.0, .22, -.97), .14, -.26, (1, 0, 0), -90.0), (.31, (-.05, 1.62, .46), (.0, .66, .75), .12, -.28, (1, 0, 0), -90.0),
                       (.38, (.0, .86, .72), (.0, -.44, .90), .08, -.30, (1, 0, 0), -90.0), (.56, (.0, .84, .70), (.0, -.46, .89), .08, -.30, (1, 0, 0), -90.0),
                       (.8333, *ready)])
        self.add("strike_3", s, flutter=.2)
        self.windows["strike_3"] = [.25, .40]

        # The Roar: gathers for half a second, bursts, and has to be held.
        low = [(-.34, .96, .02), (-.58, -.10, -.80), .12, -.26, (-.5, 0, .85), 0.0]
        up = [(-.02, 1.26, .50), (.0, .80, .60), .10, -.28, (1, 0, 0), -90.0]
        s = self.stand(.5)
        s.hips(y=s.curve([(0, -.03), (.35, -.17), (.5, -.20)]), z=s.curve([(0, 0), (.5, -.05)]), yaw=s.curve([(0, -5), (.35, -34), (.5, -38)]), keep_feet=False)
        s.step("l", [(0, (0, 0, .10)), (.12, (.02, .05, .18)), (.25, (.05, 0, .26))], [(0, (8, 0))])
        s.step("r", [(0, (-.03, 0, -.14)), (.3, (-.08, 0, -.22))], [(0, (-32, 0)), (.3, (-48, 0))])
        s.spine(yaw=s.curve([(0, 0), (.35, -30), (.5, -36)]), pitch=s.curve([(0, 6), (.5, 16)]), level_head=.95)
        self.swing(s, [(0, *ready), (.30, *low), (.5, (-.36, .93, -.02), *low[1:])])
        self.add("roar_charge", s)
        s = self.stand(.7)
        t = np.arange(len(s)) / FPS
        kick = np.exp(-np.maximum(t - .12, 0) / .16) * (t >= .10)
        s.hips(y=s.curve([(0, -.20), (.10, -.10), (.20, -.14), (.45, -.12), (.7, -.03)]), z=s.curve([(0, -.05), (.10, .14), (.24, .06), (.7, 0)]),
               yaw=s.curve([(0, -38), (.10, 6), (.45, 4), (.7, -5)]), keep_feet=False)
        s.step("l", [(0, (.05, 0, .26)), (.5, (.05, 0, .26)), (.7, (0, 0, .10))], [(0, (8, 0))])
        s.step("r", [(0, (-.08, 0, -.22)), (.5, (-.08, 0, -.22)), (.7, (-.03, 0, -.14))], [(0, (-48, 0)), (.10, (-34, 18)), (.5, (-34, 4)), (.7, (-32, 0))])
        s.spine(yaw=s.curve([(0, -36), (.10, 8), (.7, 0)]), pitch=s.curve([(0, 16), (.10, -4), (.22, 12), (.7, 6)]) - 5 * kick * np.sin(t * 90), level_head=.8)
        s.head(pitch=s.curve([(0, 0), (.12, -14), (.4, -8), (.7, 0)]))
        self.swing(s, [(0, *low), (.05, (-.20, 1.06, .34), (-.50, .20, .72), .12, -.27, (.5, 0, .6), -45.0), (.10, *up), (.22, (-.02, 1.20, .40), *up[1:]),
                       (.46, (-.02, 1.20, .42), *up[1:]), (.7, *ready)])
        self.add("roar", s, flutter=.9)
        self.windows["roar"] = [.10, .24]

        s = self.stand(.38)
        t = s.curve
        s.hips(y=t([(0, 0), (.08, -.07), (.38, -.02)]), z=t([(0, 0), (.08, -.12), (.38, -.03)]), yaw=t([(0, 0), (.08, 14), (.38, 0)]))
        s.spine(yaw=t([(0, 0), (.07, 24), (.38, 0)]), pitch=t([(0, 4), (.08, -14), (.20, 16), (.38, 5)]), roll=t([(0, 0), (.08, -10), (.38, 0)]))
        s.head(pitch=t([(0, 0), (.06, -12), (.18, 16), (.38, 0)]))
        self.add("hurt", self.carry(s.fingers("l", .5), .96, .14, .33, 40, yaw=18, swing=0, bob=1.2))

    def dodging(self):
        body = self.lib("roll").cut(.12, 1.22).retime(.55)
        s = Stage(body)
        chest = s.position("spine_top")
        turned = quat.mul(s.rotation("spine_top"), quat.inv(self.skel.rest_global()[0][s.clip.i("spine_top")])[None])
        at = chest + quat.rotate(turned, np.array([-.24, -.24, .20]))
        s.grasp("r", at, quat.rotate(turned, np.array([.35, .90, .10])), quat.rotate(turned, np.array([1.0, 0, 0])), slide=0.0)
        self.add("roll", s.fingers("r", 1).fingers("l", .8), flutter=.1)

        s = Stage(self.lib("jump-air").make_loop(.2).retime(.9))
        self.add("fall", self.carry(s, 1.12, .12, .42, 30, yaw=20, swing=0, bob=1), flutter=.8)
        s = Stage(self.lib("jump-land").cut(0, .55).retime(.30))
        self.add("jump_down", self.carry(s, .92, .12, .36, 24, yaw=12, swing=.2, bob=1))


def make(model, m2m, only=None):
    moves = Moves(model.skel, m2m)
    for group in (moves.standing, moves.walking, moves.spinning, moves.fighting, moves.dodging):
        group()
    return moves.clips, moves.speeds, moves.windows
