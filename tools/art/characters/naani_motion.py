"""Clips of Naani and of Mirdath.

She is quick and exact where he is heavy. Sizes that must agree with him: she
walks 0.72 m to his left with her right hand in his, and `carried` fits the bone
`carry` of the Wanderer (attach her root there with an identity transform).

`collapse`, `lie` and `carried` keep her right hand closed round a stone, and
`wake` begins with that hand: it knocks the Word, then opens.
"""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.clips import FPS, ClipLibrary
from lib.human_rig import NAMES, source
from lib.secondary import Chains
from lib.stage import Stage, gait, wave

from . import human, mirdath, naani
from .wanderer_motion import WORD

STAFF = False
VIEW = dict(cell=(150, 180), scale=84, center_y=.85)
SHUT = 47.0         # degrees that close an eyelid


def body_capsules(legs=.108, chest=.125):
    out = [("pelvis", "spine_top", chest + .01), (("spine_top", (0, -.05, -.02)), ("spine_top", (0, .13, -.02)), chest + .015)]
    limbs = [("thigh_l", "calf_l", legs), ("thigh_r", "calf_r", legs), ("calf_l", "foot_l", legs * .75), ("calf_r", "foot_r", legs * .75)]
    return out, limbs


class Moves:
    def __init__(self, skel, m2m, with_cloak=True, hair=0):
        self.skel = skel
        self.lib = ClipLibrary(m2m / "human/animations", skel, source(m2m), NAMES)
        self.clips, self.speeds, self.windows = {}, {}, {}
        self.still = self.lib("idle-subtle").hold(0, .1, False)
        trunk, limbs = body_capsules()
        _, pos = skel.rest_global()
        end = lambda chain: 2 * pos[skel.index[chain[-1]]] - pos[skel.index[chain[-2]]]
        config = mirdath.SKIRT if hair else naani.SKIRT
        names = [[f"cloak_skirt_{c}_{k + 1}" for k in range(len(config["joints"]) - 1)] for c in range(config["chains"])]
        self.cloth = [Chains(skel, names, [end(c) for c in names], limbs, stiff=.09, drag=.15, spacing=.30, ring=True)]
        if with_cloak:
            names = [[f"cloak_{c}_{k}" for k in (1, 2, 3, 4)] for c in "abcde"]
            arms = [(f"upperarm_{s}", f"lowerarm_{s}", .085) for s in "lr"] + [(f"lowerarm_{s}", f"wrist_{s}", .070) for s in "lr"]
            self.cloth.append(Chains(skel, names, [end(c) for c in names], trunk + limbs + arms, stiff=.05, drag=.13, spacing=.30))
        if hair:
            names = [[f"cloak_hair_{c}_{k + 1}" for k in range(3)] for c in range(hair)]
            self.cloth.append(Chains(skel, names, [end(c) for c in names], [(a, b, r * .88) for a, b, r in trunk], stiff=.16, drag=.10, spacing=.35))

    def dress(self, clip, travel=(0, 0, 0), **options):
        for chains in self.cloth:
            clip = chains.bake(clip, travel, **options)
        return clip

    def add(self, name, stage, speed=0.0, **options):
        if speed:
            self.speeds[name] = round(float(speed), 3)
        self.clips[name] = (stage.clip, (0, 0, speed), options)

    def finish(self, only=None):
        clips = {n: self.dress(c, t, **o) for n, (c, t, o) in self.clips.items() if not only or n in only}
        return clips, self.speeds, self.windows

    def stand(self, seconds, loop=False, pose=None):
        return Stage.stand(self.skel, seconds, loop, pose or self.still)

    # -- small shared things ------------------------------------------------
    def lids(self, stage, closed=0.0, blinks=()):
        """0 open, 1 shut; blinks: seconds at which she blinks."""
        t = np.arange(len(stage)) / FPS
        shut = np.broadcast_to(np.asarray(closed, float), t.shape).copy()
        for at in blinks:
            shut = np.maximum(shut, np.exp(-(((t - at) / .06) ** 2)))
        for side in "lr":
            stage.clip = stage.clip.turn(f"eyelid_{side}", SHUT * shut, space="local")
        return stage

    def ease_hands(self, stage, curl=.40):
        for side in "lr":
            stage.fingers(side, curl, thumb=curl * .7, spread=.05)
        return stage

    def turned(self, stage, bone):
        return quat.mul(stage.rotation(bone), quat.inv(self.skel.rest_global()[0][stage.clip.i(bone)])[None])

    def give_hand(self, stage):
        """Her right hand, out and a little back, in his left."""
        chest, wrist = stage.position("spine_top"), stage.position("wrist_r")
        at = np.array([-.33, .84, .06]) + (chest - chest.mean(0)) * .5 + (wrist - wrist.mean(0)) * .3
        stage.grasp("r", at, (-.10, -.12, 1.0), palm=(.90, .35, .1), elbow=(-.5, -.5, -1.0))
        return stage.fingers("r", .50, thumb=.45)

    def fist(self, stage, side="r", w=1.0):
        """Closed round a stone the size of a plum."""
        return stage.fingers(side, .74 * np.asarray(w, float) + .28 * (1 - np.asarray(w, float)), thumb=.55 * np.asarray(w, float) + .2)


def common(m):
    lib = m.lib
    n = 144
    s = Stage(lib("idle-subtle", True).retime(n / FPS))
    s.hips(x=.018 + .012 * wave(n, 1), roll=2.5 + 1.2 * wave(n, 1), yaw=5).spine(yaw=-4, roll=-3 - 1.0 * wave(n, 1), pitch=1 + 1.0 * wave(n, 2), level_head=.7)
    s.head(yaw=10 * wave(n, 1, .2) + 4 * wave(n, 2, .5), pitch=1.5 * wave(n, 2))
    m.add("idle", m.lids(m.ease_hands(s), 0, (1.3, 3.9)))

    body, v = gait(lib("walk-female", True), .90, scale=1.24, lift=.95)
    s = Stage(body).spine(pitch=4, level_head=.8)
    m.add("walk", m.ease_hands(s), v)
    body, v = gait(lib("run-female", True).blend(lib("polearm-run", True), .5), .70, scale=1.12)
    m.add("jog", m.ease_hands(Stage(body).spine(pitch=5, level_head=.9), .5), v)
    body, v = gait(lib("sprint", True).blend(lib("run-female", True), .35), .60, scale=.84)
    m.add("run", m.ease_hands(Stage(body).spine(pitch=5, level_head=1.0), .55), v, flutter=.22)
    m.add("crouch_idle", m.lids(m.ease_hands(Stage(lib("crouch-idle", True).retime(3.2)).head(yaw=16 * wave(96, 1))), 0, (1.0, 2.6)))
    body, v = gait(lib("walk-stealth", True), 1.10, scale=1.05)
    m.add("crouch_walk", m.ease_hands(Stage(body)), v)
    body, v = gait(lib("walk-female", True), .933, scale=1.20, lift=.95)
    s = Stage(body).spine(pitch=3, level_head=.8).fingers("l", .3)
    m.add("hand_walk", m.give_hand(s), v)
    s = Stage(lib("idle-subtle", True).retime(4.0)).hips(roll=2, yaw=-6).head(yaw=-10 + 9 * wave(120, 1), pitch=2).fingers("l", .3)
    m.add("hand_idle", m.lids(m.give_hand(s), 0, (.9, 3.1)))

    # Hearing what he cannot: she stops dead, one hand out low: wait.
    n = 96
    s = m.stand(n / FPS, True)
    s.hips(y=-.035, z=-.02, yaw=-8).spine(yaw=-10 + 1.5 * wave(n, 1), pitch=5, roll=4).head(yaw=-26 + 5 * wave(n, 1), roll=11, pitch=-3)
    s.grasp("l", np.array([.30, .92, .42]), (-.55, .10, .35), palm=(0, -.8, .6), elbow=(.8, -.6, -.4))
    s.fingers("l", .08, spread=1.3).fingers("r", .35)
    m.add("listen", m.lids(s, .55 + .10 * wave(n, 1)))

    s = m.stand(1.7)
    k = s.curve([(0, 0), (.32, 1.04), (.45, 1), (1.25, 1), (1.7, 0)])
    s.spine(yaw=10 * k, pitch=3 * k, level_head=.9)
    s.grasp("r", np.array([-.20, 1.36, .02]) + np.array([.02, .02, .58]) * k[:, None], (.75, .65, .05), palm=(.6, -.75, .0), weight=k, elbow=(-.7, -1, 0))
    s.fingers("r", .30 + .45 * k).fingers("r", .30 - .26 * k, only=("index",)).fingers("l", .3)
    m.add("point", m.lids(s))

    body = lib("overhandthrow").cut(.22, 1.05).retime(.9)
    body = body.blend(m.stand(.9).spine(pitch=8).clip, .40, ["pelvis", *(f"{b}_{k}" for b in ("thigh", "calf", "foot") for k in "lr")])
    s = Stage(body).fingers("l", .3)
    m.add("throw", s.fingers("r", s.curve([(0, .7), (.40, .7), (.48, .1), (.9, .3)])))
    m.windows["throw"] = [.43, .47]

    n = 60
    s = Stage(lib("crouch-idle", True).retime(n / FPS))
    s.spine(pitch=18 + 1.2 * wave(n, 3)).head(pitch=16)
    crown = s.position("head")
    turn = m.turned(s, "head")
    for side, k in (("l", 1), ("r", -1)):
        s.grasp(side, crown + quat.rotate(turn, np.array([k * .075, .175, -.03 + .03 * k])), quat.rotate(turn, np.array([-k * .75, .1, .65])), palm=quat.rotate(turn, np.array([-k * .25, -1.0, 0])),
                elbow=(k * .8, -.2, .9))
        s.fingers(side, .30)
    m.add("cower", m.lids(s, .85))

    s = m.stand(.5)
    k = s.curve([(0, 0), (.09, 1), (.22, .85), (.5, .25)])
    s.hips(y=-.05 * k, z=-.10 * k, yaw=10 * k).spine(pitch=-9 * k, yaw=14 * k).head(yaw=-24 * k, pitch=-6 * k)
    s.grasp("l", s.position("spine_top") + (.10, -.02, .27), (-.6, .8, 0), palm=(.1, .2, 1), weight=k, elbow=(1, -.8, 0)).fingers("l", .15, spread=1.5).fingers("r", .5)
    m.add("startle", m.lids(s, 0))

    hug = lib("sit-ground-crying", True).retime(4.0)
    s = Stage(hug)
    s.spine(pitch=-9 + 1.2 * wave(len(s), 1)).head(pitch=-22, yaw=9 * wave(len(s), 1, .3))
    m.add("sit", m.lids(m.ease_hands(s), 0, (.8, 2.9)))
    seat = s.clip.hold(0, .1, False)
    up = lib("laytoidle").cut(.48, 1.533).retime(1.1)
    k = np.clip(np.arange(len(up)) / FPS / .35, 0, 1)
    m.add("stand_up", m.lids(m.ease_hands(Stage(up.blend(seat, 1 - k * k * (3 - 2 * k)))), 0, (.3,)))

    s = m.stand(3.0)
    k = s.curve([(0, 0), (.75, 1), (3.0, 1)])
    s.hips(z=.05 * k, y=.012 * k).spine(pitch=5 * k, roll=-2 * k).head(yaw=-34 * k, pitch=6 * k, roll=-12 * k)
    s.grasp("l", s.curve([(0, (.28, .95, .25)), (.6, (.24, 1.34, .52)), (3.0, (.12, 1.38, .56))]), (-.85, .35, .2), palm=(-.15, -.1, -1.0), weight=k, elbow=(1, -.3, .3))
    s.grasp("r", s.curve([(0, (-.28, .95, .25)), (.7, (-.27, 1.16, .52)), (3.0, (-.13, 1.18, .58))]), (.85, .30, .2), palm=(.15, 0, -1.0), weight=k, elbow=(-1, -.5, .2))
    m.add("embrace", m.lids(m.ease_hands(s, .25), s.curve([(0, 0), (.9, 0), (1.3, 1), (3.0, 1)])))

    # Sending the Word, as he does.
    s = m.stand(4.0)
    t = np.arange(len(s)) / FPS
    knock = sum(strong * np.where(t < at + .2, np.exp(-((t - at - .2) / .045) ** 2), np.exp(-((t - at - .2) / .11) ** 2)) for at, strong in WORD)
    lift = sum(strong * np.exp(-((t - at - .03) / .085) ** 2) for at, strong in WORD)
    hold = human.ramp(t, 0, .16) * (1 - human.ramp(t, 3.55, 4.0))
    s.spine(pitch=(2 + 3 * knock) * hold, level_head=.4).head(pitch=6 * hold + 2 * knock)
    turn = m.turned(s, "spine_top")
    chest = s.position("spine_top") + quat.rotate(turn, np.array([-.04, .055, .125]))
    ahead = quat.rotate(turn, np.array([-.25, 0, 1.0]))
    s.grasp("r", chest + ahead * (.045 + .12 * np.clip(lift - knock, 0, 1))[:, None], (.55, .80, .1), palm=(.2, -.1, -1.0), weight=hold, elbow=(-1.0, -.6, .1))
    m.add("call", m.lids(s.fingers("r", .3 + .6 * hold).fingers("l", .3), .9 * hold))

    # Round to look at whoever is behind her. The body turns 180 degrees to her left within the clip.
    m.add("turn", m.lids(m.ease_hands(Stage(lib("turn-left-180").cut(.15, 2.35).retime(1.8))), 0, (.5,)))

    s = m.stand(2.4)
    k = s.curve([(0, 0), (.6, 1), (1.8, 1), (2.4, 0)])
    s.head(yaw=-12 * k, pitch=12 * k)
    hook = np.sin(np.clip((np.arange(len(s)) / FPS - .8) / .9, 0, 1) * np.pi * 2) * .012
    s.grasp("r", np.array([-.29, 1.02, .42]) + np.stack([0 * hook, hook, 0 * hook], 1), (0, 1.0, .1), palm=(.9, 0, -.3), weight=k, elbow=(-.8, -1, 0))
    s.fingers("r", .3 + .6 * k).fingers("r", .3 - .08 * k, only=("pinky",)).fingers("l", .3)
    m.add("pinky", m.lids(s, 0, (1.2,)))


def stillness(m):
    """Falling, being carried, lying, waking."""
    lib = m.lib
    n = 120
    bed = Stage(lib("sleeping").hold(0, 1, False))
    # One hand on her breast, the other at her side round the stone.
    bed.grasp("l", bed.position("spine_top") + (.030, .125, .075), (-.35, .1, -.93), palm=(0, -1, 0), elbow=(1, .1, .3)).fingers("l", .22)
    flat = bed.position("pelvis")[0]
    beside = np.array([-.30, .052, flat[2] + .10])
    bed.grasp("r", beside, (.10, .97, -.20), palm=(1.0, -.05, .05), elbow=(-1, .1, -.3))
    m.fist(bed)
    pose = bed.clip.hold(0, .1, False)
    m.add("lie", m.lids(m.stand(n / FPS, True, pose), 1.0))

    # Her knees go; there is no cry. Ends exactly as `lie` begins.
    back = lib("laytoidle").reverse().retime(1.9, warp=lambda u: np.interp(u, [0, .30, .62, 1], [0, .38, .80, 1]))
    c = np.arange(len(back)) / FPS
    s = Stage(back.blend(pose, human.ramp(c, 1.05, 1.9)))
    w = human.ramp(c, 0, .5) * (1 - human.ramp(c, 1.2, 1.9))
    s.head(pitch=20 * w, roll=16 * w, yaw=10 * w).spine(roll=5 * w)
    m.fist(s, w=np.ones(len(s)))
    m.add("collapse", m.lids(s, s.curve([(0, 0), (.35, .35), (.8, 1), (1.9, 1)])))

    # In his left arm, against his shoulder, facing back the way they came.
    s = m.stand(4.0, True)
    n = len(s)
    breath = wave(n, 1)
    s.clip = s.clip.turn("pelvis", y=148).turn("pelvis", x=0, z=0)
    seat = np.array([.015, -.075, .045])
    s.clip = s.clip.move(*(seat - s.position("pelvis")[0]))
    s.spine(pitch=0).clip = s.clip
    # She leans into him: towards -Z and a little to his right in his frame.
    for bone, share in (("spine_01", .3), ("spine_02", .35), ("spine_top", .35)):
        s.clip = s.clip.turn(bone, x=-19 * share - .4 * breath, z=7 * share)
    s.clip = s.clip.turn("neck_01", x=-14, z=9).turn("head", x=-13, z=12, y=-16)
    hips = s.position("thigh_l"), s.position("thigh_r")
    rest_foot = s.rotation("foot_l"), s.rotation("foot_r")
    for side, hip, foot, (x, y, z) in (("l", hips[0], rest_foot[0], (.40, -.44, .12)), ("r", hips[1], rest_foot[1], (.45, -.40, -.06))):
        droop = quat.mul(quat.euler(y=-60, x=0), quat.mul(quat.axis_angle((.5, 0, .85), 32.0), foot))
        s.foot(side, hip + np.array([x, y, z]) + np.stack([0 * breath, .004 * breath, 0 * breath], 1), droop, knee=(.8, .9, .25))
    neck = s.position("spine_top")
    s.grasp("r", neck + (.02, -.36, -.34) + np.stack([0 * breath, .003 * breath, .004 * breath], 1), (-.25, -.95, .15), palm=(.35, .0, .95), elbow=(-.3, -.4, -1.0))
    s.grasp("l", neck + (.20, -.40, .16), (-.4, -.75, .5), palm=(-.9, .1, -.3), elbow=(1, -.4, .5)).fingers("l", .30)
    m.fist(s)
    m.add("carried", m.lids(s, 1.0), flutter=.1, floor=None)

    # On the Last Road. First only the hand.
    s = m.stand(9.0, False, pose)
    t = np.arange(len(s)) / FPS
    first = 1.2
    raised = np.zeros(len(s))
    for at, strong in WORD:
        hit = first + at
        up = np.where(t < hit, np.exp(-((t - hit + .13) / .085) ** 2), 0) * np.where(t < hit, 1, 0)
        raised = np.maximum(raised, (.030 + .040 * strong) * up * np.clip((hit - t) / .06, 0, 1))
    grow = human.ramp(t, .55, 1.0) * .006
    s.grasp("r", beside + np.stack([0 * t, raised + grow * (1 - human.ramp(t, first + 1.8, first + 1.9)), 0 * t], 1), (.10, .97, -.20), palm=(1.0, -.05, .05), elbow=(-1, .1, -.3))
    opened = human.ramp(t, 3.95, 4.55)
    rise = lib("laytoidle").cut(0, .62).retime(9.0, warp=lambda u: np.interp(u, [0, .60, .92, 1], [0, 0, 1, 1]))
    k = human.ramp(t, 5.0, 6.4)
    keep = s.clip
    s.clip = keep.blend(rise, k)
    s.fingers("r", .74 - .62 * opened, thumb=.55 - .45 * opened).fingers("l", .22)
    s.head(yaw=-18 * human.ramp(t, 4.7, 5.6) * (1 - .4 * human.ramp(t, 7.5, 8.6)), pitch=-6 * human.ramp(t, 6.4, 7.6))
    lids = s.curve([(0, 1), (4.55, 1), (4.85, .62), (5.05, 1), (5.5, .25), (6.3, 0), (9.0, 0)])
    m.add("wake", m.lids(s, lids, (7.1,)))
    # knock: the four beats. open: when the stone leaves the hand.
    m.windows["wake_knock"] = [round(first + at, 3) for at, _ in WORD]
    m.windows["wake_open"] = [4.15, 4.55]


def make(model, m2m, only=None):
    m = Moves(model.skel, m2m)
    common(m)
    stillness(m)
    return m.finish(only)


def make_mirdath(model, m2m, only=None):
    m = Moves(model.skel, m2m, with_cloak=False, hair=len(mirdath.HAIR))
    lib = m.lib
    # Hands on the top bar of the gate, rocking a little to the tune.
    n = 192
    s = Stage(lib("idle-subtle", True).retime(n / FPS))
    s.hips(x=.030 * wave(n, 2), roll=3.0 * wave(n, 2), z=.02).spine(pitch=7 + 1.2 * wave(n, 4), roll=-2.5 * wave(n, 2), level_head=.6)
    s.head(roll=7 * wave(n, 2, .06), yaw=8 * wave(n, 1), pitch=2 + 2 * wave(n, 4, .1))
    for side, k in (("l", 1), ("r", -1)):
        s.grasp(side, (k * .24, 1.02, .40), (-k, 0, .12), palm=(0, -1, .1), elbow=(k * .7, -.6, -.6)).fingers(side, .42 + .06 * k * wave(n, 4), thumb=.2)
    m.add("idle_hum", m.lids(s, .18, (1.6, 4.4)), flutter=.5)

    s = Stage(lib("turn-left-180").cut(.05, 2.40).retime(2.6))
    t = np.arange(len(s)) / FPS
    s.head(yaw=26 * human.ramp(t, .0, .7) * (1 - human.ramp(t, 1.2, 2.2)), roll=5 * human.ramp(t, 1.6, 2.4))
    m.add("turn", m.lids(m.ease_hands(s), 0, (.7,)), flutter=.5)

    body, v = gait(lib("walk-female", True), 1.20, scale=1.05)
    s = Stage(body).spine(yaw=3 * wave(len(body), 1)).head(yaw=5 * wave(len(body), 1, .3))
    m.add("walk", m.ease_hands(s, .22), v)

    s = m.stand(2.8)
    k = s.curve([(0, 0), (1.1, 1), (2.8, 1)])
    s.hips(z=.05 * k, yaw=6 * k).spine(pitch=6 * k, yaw=8 * k, level_head=1.0).head(roll=4 * k, pitch=-3 * k)
    s.grasp("r", np.array([-.18, 1.05, .24]) + np.array([.02, .16, .40]) * k[:, None], (.35, .75, .20), palm=(.80, .30, .45), weight=k, elbow=(-.7, -1, -.1))
    m.add("reach", m.lids(s.fingers("r", .30 - .18 * k, spread=.8).fingers("l", .3), 0, (1.8,)), flutter=.4)
    return m.finish(only)
