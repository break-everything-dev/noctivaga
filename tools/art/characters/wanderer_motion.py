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

    def __init__(self, skel, cloaked=True, skirts=True):
        _, pos = skel.rest_global()
        self.parts = []
        if cloaked:
            self.parts.append(self._cloak(skel, pos))
        for side in "lr" if skirts else "":
            names, ends = human.skirt_chains(skel, side)
            self.parts.append(Chains(skel, names, ends, capsules(False)[2:], stiff=.10, drag=.13, spacing=.30, outward=True))

    @staticmethod
    def _cloak(skel, pos):
        cloak = [[f"cloak_{c}_{k}" for k in (1, 2, 3, 4)] for c in "abcde"]
        # The joints are evenly spaced, so the last bone ends where the one before suggests.
        tips = [2 * pos[skel.index[c[3]]] - pos[skel.index[c[2]]] for c in cloak]
        return Chains(skel, cloak, tips, capsules(), stiff=.05, drag=.13, spacing=.30)

    def __call__(self, clip, travel=(0, 0, 0), **options):
        for chains in self.parts:
            clip = chains.bake(clip, travel, **options)
        return clip


class Moves:
    """Collects clips; each group of clips is one method. Without the Diskos (armed = False) the right arm is his own."""

    armed = True

    def __init__(self, skel, m2m, cloak=True, skirts=True):
        self.skel = skel
        self.lib = ClipLibrary(m2m / "human/animations", skel, source(m2m), NAMES)
        self.dress = Wardrobe(skel, cloak, skirts)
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
        if not self.armed:
            return stage.fingers("r", .40, thumb=.25)
        chest, hand = stage.position("spine_top"), stage.position("wrist_r")
        own = (hand - hand.mean(0)) * swing
        middle = chest.mean(0) if stage.clip.loop else chest[0]
        centre = np.array([-out, height, forward]) + own + (chest - middle) * bob
        up, side = np.radians(tilt) + own[:, 2] * 1.1, np.radians(yaw)
        axis = np.stack([-np.sin(side) * np.cos(up), np.sin(up), np.cos(side) * np.cos(up)], -1)
        stage.grasp("r", centre, axis, palm=(1, 0, 0), slide=0.0)
        return stage.fingers("r", 1.0)

    def plant(self, stage, at=(-.36, .15), hold=.34, lean=(-.05, .03), weight=1.0):
        """Upright, its foot on the ground, the hand high on the rod."""
        if not self.armed:
            return stage.fingers("r", .40, thumb=.25)
        axis = quat.normalize(np.array([lean[0], 1.0, lean[1]]))
        origin = np.array([at[0], 0, at[1]]) - axis * FOOT
        stage.staff(origin, axis, right=hold, palm=(1, 0, .25), weight=weight)
        return stage.fingers("r", 1.0)

    def guard(self, stage, bob=.9):
        """Both hands, the disc up and forward on his left: ready to strike."""
        if not self.armed:
            return stage.fingers("r", .40, thumb=.25)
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


    # -- the Night-Hearing ----------------------------------------------------
    def listening_pose(self, stage, amount=1.0, sway=0.0):
        """Weight on the planted staff, head bowed and turned, the left hand behind the ear."""
        w = np.broadcast_to(np.asarray(amount, float), (len(stage),))
        stage.hips(y=-.05 * w, x=-.03 * w, yaw=6 * w)
        stage.spine(yaw=(10 + sway) * w, pitch=12 * w, roll=-5 * w).head(yaw=(24 + sway * 1.5) * w, pitch=10 * w, roll=-13 * w)
        axis = quat.normalize(np.array([.06, 1.0, -.10]))
        if not self.armed:
            stage.fingers("r", .40, thumb=.25)
        else:
            stage.staff(np.array([-.33, 0, .33]) - axis * FOOT, axis, right=.34, palm=(1, 0, -.2), weight=1.0).fingers("r", 1)
        ear = stage.position("head") + quat.rotate(self.turned(stage, "head"), np.array([.150, .050, .020]))
        stage.grasp("l", ear, quat.rotate(self.turned(stage, "head"), np.array([-.35, .75, .55])),
                    quat.rotate(self.turned(stage, "head"), np.array([-.75, -.2, .62])), weight=w, elbow=(1.0, -.6, .1))
        return stage.fingers("l", .45 * (1 - w) + .22 * w, thumb=.15)

    def turned(self, stage, bone):
        """How far a bone has turned from its rest pose, as a global rotation per frame."""
        return quat.mul(stage.rotation(bone), quat.inv(self.skel.rest_global()[0][stage.clip.i(bone)])[None])

    def hearing(self):
        s = self.stand(.4)
        self.add("listen_enter", self.listening_pose(s, human.ramp(np.arange(len(s)) / (len(s) - 1), 0, .95)))
        n = 120
        s = Stage(self.lib("idle-subtle", True).retime(n / FPS))
        self.add("listen", self.listening_pose(s, 1.0, 3.5 * wave(n, 1)))

        body, v = gait(self.lib("walk-cautious", True), 1.267, scale=1.45, lift=1.1)
        s = Stage(body)
        n = len(s)
        s.hips(y=-.04).spine(pitch=12, yaw=5 * wave(n, 1), level_head=.3).head(yaw=16 + 6 * wave(n, 1, .3), roll=-9)
        ear = s.position("head") + quat.rotate(self.turned(s, "head"), np.array([.150, .050, .020]))
        turn = self.turned(s, "head")
        s.grasp("l", ear, quat.rotate(turn, np.array([-.35, .75, .55])), quat.rotate(turn, np.array([-.75, -.2, .62])), elbow=(1.0, -.6, .1)).fingers("l", .22, thumb=.15)
        self.add("listen_walk", self.carry(s, .84, .16, .32, 14, yaw=8, swing=.2), v)

        # Sending the Word: his fist beats it on his breast, three heavy and one light.
        n = 121
        s = self.stand(4.0)
        t = np.arange(n) / FPS
        knock = np.zeros(n)
        for at, strong in WORD:
            at += .20
            knock += strong * np.where(t < at, np.exp(-((t - at) / .045) ** 2), np.exp(-((t - at) / .11) ** 2))
        lift = np.zeros(n)
        for at, strong in WORD:
            lift += strong * np.exp(-((t - at - .20 + .17) / .085) ** 2)
        hold = human.ramp(t, 0, .16) * (1 - human.ramp(t, 3.55, 4.0))
        s.hips(y=-.02 * hold - .012 * knock).spine(pitch=(4 + 5 * knock) * hold, level_head=.4).head(pitch=9 * hold + 3 * knock)
        self.plant(s, (-.34, .20))
        out = .055 + .15 * np.clip(lift - knock, 0, 1) + .03 * (1 - hold)
        chest = s.position("spine_top") + quat.rotate(self.turned(s, "spine_top"), np.array([.055, .055, .150]))
        ahead = quat.rotate(self.turned(s, "spine_top"), np.array([.25, 0, 1.0]))
        s.grasp("l", chest + ahead * out[:, None], (-.55, .80, .1), palm=(-.2, -.1, -1.0), weight=hold, elbow=(1.0, -.55, .1))
        self.add("call", s.fingers("l", .45 + .55 * hold), flutter=.15)

    # -- using the world ------------------------------------------------------
    def using(self):
        body = self.lib("overhandthrow").mirror().cut(.22, 1.02).retime(.55)
        # Keep only part of that deep lunge.
        s = Stage(body.blend(self.stand(.55).spine(pitch=8).clip, .45, ["pelvis", *(f"{b}_{k}" for b in ("thigh", "calf", "foot") for k in "lr")]))
        fist = s.curve([(0, .8), (.24, .8), (.30, .15), (.55, .35)])
        self.add("throw", self.carry(s.fingers("l", fist), .95, .08, .36, 28, yaw=14, swing=.15, bob=1))
        self.windows["throw"] = [.27, .30]

        s = Stage(self.lib("interact").cut(.30, 2.15).retime(.9))
        self.add("interact", self.plant(s))

        body, v = gait(self.lib("push", True), 2.2)
        s = Stage(body)
        if self.armed:
            s.grasp("r", s.position("hand_r"), (.05, 1, .05), palm=(.25, 0, 1.0), slide=0.0).fingers("r", 1)
        self.add("push_door", s, v)

        self.add("salute", self.salute())

        down = Stage(self.lib("kneel").cut(.95, 2.45).retime(1.2))
        n = len(down)
        lower = human.ramp(np.arange(n) / FPS, 0, 1.0)
        pose = down.clip.cut((n - 1) / FPS, (n - 1) / FPS)
        self.add("kneel", self.kneeling(down.head(pitch=14 * lower), lower))
        n = 90
        still = self.stand(n / FPS, True, pose)
        still.spine(pitch=1.5 * wave(n, 1))
        self.add("kneel_idle", self.kneeling(still, np.ones(n)))

    def kneeling(self, stage, w):
        """The staff upright beside the knee, the hand sliding up it as he goes down; the left on the thigh."""
        if not self.armed:
            return stage.fingers("l", .35).fingers("r", .40, thumb=.25)
        axis = quat.normalize(np.array([-.04, 1.0, .03]))
        hand = .34 - .10 * w
        stage.staff(np.array([-.36, 0, .22]) - axis * FOOT, axis, right=hand, palm=(1, 0, .25)).fingers("r", 1)
        return stage.fingers("l", .35)

    def salute(self):
        """The Diskos raised and reversed: head down, held before the face, for one who goes out."""
        s = self.stand(3.0)
        s.spine(pitch=s.curve([(0, 2), (.8, -3), (2.2, -3), (3.0, 2)])).head(pitch=s.curve([(0, 0), (1.0, 0), (1.5, 10), (2.1, 8), (3.0, 0)]))
        planted = quat.normalize(np.array([-.05, 1.0, .03]))
        base = np.array([-.36, 0, .15]) - planted * FOOT
        turn = s.curve([(0, 0), (.15, 4), (.85, 180), (2.2, 180), (2.85, 4), (3.0, 0)])
        a = np.radians(turn)
        axis = np.stack([np.full(len(s), -.02) - .03 * np.cos(a), np.cos(a), -np.sin(a) * .98 + .02], -1)
        origin = s.curve([(0, base), (.25, base + (0, .16, .10)), (.55, (-.30, 1.16, .44)), (.85, (-.10, 1.30, .40)), (1.15, (-.06, 1.40, .37)),
                          (2.0, (-.06, 1.40, .37)), (2.5, (-.30, 1.14, .42)), (2.8, base + (0, .10, .06)), (3.0, base)])
        s.staff(origin, axis, right=s.curve([(0, .34), (.5, .05), (1.0, -.06), (2.2, -.06), (2.6, .05), (3.0, .34)]), palm=(1, 0, .25))
        w = s.curve([(0, 0), (.75, 0), (1.10, 1), (2.0, 1), (2.35, 0), (3.0, 0)])
        s.grasp("l", s.position("spine_top") + (.045, .05, .185), (-.75, .65, .0), palm=(-.1, 0, -1.0), weight=w, elbow=(1.0, -.7, .1))
        return s.fingers("r", 1).fingers("l", .45 + .55 * w)

    def resting(self):
        sit = self.lib("sit-ground-idle", True).retime(4.0)
        crouch = self.lib("crouch-idle").hold(0, .1, False)
        n = 34
        t = np.linspace(0, 1, n)
        body = self.stand((n - 1) / FPS).clip
        body = body.blend(crouch.hold(0, 1), human.ramp(t, 0, .55)).blend(sit.hold(0, 1), human.ramp(t, .42, 1.0))
        down = Stage(body)
        down.spine(pitch=14 * np.sin(np.pi * t) ** 2, level_head=.4)
        w = human.ramp(t, .1, .9)
        self.add("sit_down", self.resting_staff(down, w))
        up = Stage(Clip(self.skel, down.clip.q[::-1], down.clip.t[::-1], False).retime(.9))
        self.add("stand_up", up)
        s = Stage(sit)
        s.spine(pitch=4 + 1.0 * wave(len(s), 1), level_head=0).head(pitch=5, yaw=4 * wave(len(s), 1, .3))
        self.add("sit", self.resting_staff(s, np.ones(len(s))))

    def resting_staff(self, stage, w):
        """From standing at his side to leaning against his shoulder as he sits."""
        if not self.armed:
            return stage.fingers("r", .40, thumb=.25)
        w = np.asarray(w)[:, None]
        foot = np.array([-.36, 0, .15]) * (1 - w) + np.array([-.40, 0, .30]) * w
        axis = quat.normalize(np.array([-.05, 1.0, .03]) * (1 - w) + np.array([.10, 1.0, -.26]) * w)
        stage.staff(foot - axis * FOOT, axis, right=.34 * (1 - w[:, 0]) - .12 * w[:, 0], palm=(1, 0, .1))
        return stage.fingers("r", 1)

    def falling(self):
        body = self.lib("death-a").cut(1.0, 4.5).retime(2.6)
        s = Stage(body)
        self.carry(s, .92, .12, .34, 30, yaw=14, swing=.6, bob=1)
        s.let_go("r", .75, .55, (-.72, .03, .55), (-.30, .02, 1.0), (.05, 1, 0))
        s.fingers("r", s.curve([(0, 1), (.70, 1), (.9, .25), (2.6, .3)])).fingers("l", .4)
        self.add("destroyed", s)

    # -- with her -------------------------------------------------------------
    def together(self):
        def hold_hand(stage):
            move = stage.position("spine_top")
            at = np.array([.40, .86, .07]) + (move - move.mean(0)) * .5 + (stage.position("wrist_l") - stage.position("wrist_l").mean(0)) * .3
            stage.grasp("l", at, (.10, -.12, 1.0), palm=(.92, -.25, .1), elbow=(.5, -.5, -1.0))
            return stage.fingers("l", .52, thumb=.4)

        body, v = gait(self.lib("walk", True), .967, scale=1.28, lift=.9, narrow=.85)
        s = Stage(body).spine(pitch=4, level_head=.8)
        self.add("hand_walk", self.carry(hold_hand(s), .93, .10, .295, 34, yaw=6, swing=.25), v)
        s = Stage(self.lib("idle-subtle", True).retime(4.0)).head(yaw=8 + 8 * wave(120, 1), pitch=3)
        self.add("hand_idle", self.plant(hold_hand(s)))

        n = 120
        s = self.stand(n / FPS, True)
        s.hips(y=-.02 - .006 * wave(n, 1), x=-.03).spine(pitch=-3 + 1.5 * wave(n, 1), roll=-4)
        self.add("carry_idle", self.carry(self.cradle(s), .95, .14, .34, 26, yaw=14, swing=0, bob=1))
        body, v = gait(self.lib("walk-carry", True), 1.0, scale=1.42, lift=.9)
        n = len(body)
        s = Stage(body).hips(x=-.02).spine(pitch=-5, roll=-4 + 2 * wave(n, 1), level_head=.6)
        self.add("carry_walk", self.carry(self.cradle(s), .93, .12, .34, 24, yaw=14, swing=.25, bob=.9), v)

        s = self.stand(.7333)
        t = s.curve
        s.hips(y=t([(0, -.03), (.18, -.06), (.34, -.10), (.7333, -.03)]), yaw=t([(0, 0), (.18, -16), (.34, 14), (.46, 16), (.7333, 0)]), x=-.03, keep_feet=False)
        s.step("l", [(0, (0, 0, .08))], [(0, (10, 0))]).step("r", [(0, (-.03, 0, -.10))], [(0, (-28, 0)), (.18, (-30, 0)), (.34, (-20, 16)), (.7333, (-28, 0))])
        s.spine(yaw=t([(0, 0), (.18, -20), (.34, 16), (.46, 20), (.7333, 0)]), pitch=t([(0, -3), (.18, -4), (.34, 6), (.7333, -3)]), roll=-4, level_head=.9)
        self.cradle(s)
        rest = [(-.34, .95, .16), (-.20, .42, .88), (1, 0, 0), 0.0]
        rows = [(0, *rest), (.18, (-.52, 1.32, -.02), (-.80, .42, -.42), (-.4, 0, .9), 0.0), (.26, (-.36, 1.20, .38), (-.50, .06, .86), (.85, 0, .4), 0.0),
                (.34, (-.08, 1.04, .50), (.58, -.12, .80), (.75, 0, -.6), 0.0), (.46, (.0, .98, .46), (.76, -.18, .60), (.6, 0, -.8), 0.0), (.7333, *rest)]
        pick = lambda k: t([(row[0], row[k]) for row in rows])
        s.staff(pick(1), pick(2), right=0.0, palm=pick(3), roll=pick(4)).fingers("r", 1)
        self.add("carry_strike", s, flutter=.2)
        self.windows["carry_strike"] = [.20, .35]

        s = self.stand(3.0)
        t = s.curve
        w = t([(0, 0), (.8, 1), (3.0, 1)])
        s.hips(z=.02 * w).spine(pitch=9 * w, roll=2 * w).head(pitch=16 * w, yaw=16 * w, roll=8 * w)
        s.grasp("l", t([(0, (.34, .95, .20)), (.7, (.16, 1.18, .54)), (3.0, (.05, 1.20, .50))]), (-.55, .82, -.15), palm=(-.5, 0, -.9), weight=w, elbow=(1, -.5, .2))
        axis = quat.normalize(np.array([.10, 1.0, .02]))
        if self.armed:
            s.staff(np.array([-.30, 0, .46]) - axis * FOOT, axis, right=.36, palm=(.8, 0, -.5), elbow=(-1, -.6, .1)).fingers("r", 1)
        else:
            s.grasp("r", t([(0, (-.34, .95, .20)), (.7, (-.18, 1.30, .54)), (3.0, (-.07, 1.34, .52))]), (.55, .82, -.15), palm=(.5, 0, -.9), weight=w, elbow=(-1, -.4, .2)).fingers("r", .40 - .15 * w)
        s.fingers("l", .45 - .2 * w)
        self.add("embrace", s)

        s = self.stand(2.4)
        t = s.curve
        w = t([(0, 0), (.6, 1), (1.8, 1), (2.4, 0)])
        s.head(yaw=18 * w, pitch=10 * w)
        hook = np.sin(np.clip((np.arange(len(s)) / FPS - .8) / .9, 0, 1) * np.pi * 2) * .012
        s.grasp("l", np.array([.30, 1.05, .40]) + np.stack([0 * hook, hook, 0 * hook], 1), (.0, 1.0, .1), palm=(-.9, 0, -.3), weight=w, elbow=(.8, -1, 0))
        s.fingers("l", .45 + .5 * w).fingers("l", .45 - .20 * w, only=("pinky",))
        self.add("pinky", self.plant(s))

    def cradle(self, stage):
        """Left arm under her; the bone `carry` is where she is attached."""
        chest = stage.position("spine_top")
        at = chest + quat.rotate(self.turned(stage, "spine_top"), np.array([.185, -.305, .330]))
        across = quat.rotate(self.turned(stage, "spine_top"), np.array([[-.10, .10, 1.0], [-.55, .82, .05]]).repeat(len(stage), 0).reshape(2, len(stage), 3))
        stage.grasp("l", at, across[0], palm=across[1], elbow=(1.0, -.9, -.5))
        return stage.fingers("l", .30, thumb=.1)


GROUPS = ("standing", "walking", "spinning", "fighting", "dodging", "hearing", "using", "resting", "falling", "together")


def make(model, m2m, only=None, moves=None):
    """All clips, their ground speeds and hit windows. only: names, for quick previews."""
    moves = moves or Moves(model.skel, m2m)
    if only:
        dress = moves.dress
        moves.dress = lambda clip, *a, **k: clip
        for group in GROUPS:
            getattr(moves, group)()
        moves.dress = dress
        moves.clips = {n: dress(c) for n, c in moves.clips.items() if n in only}
    else:
        for group in GROUPS:
            getattr(moves, group)()
    return moves.clips, moves.speeds, moves.windows
