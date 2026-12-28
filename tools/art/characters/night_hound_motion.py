"""Clips of the Night-Hound. The head hangs low, the jaw never quite shuts, the weight is in front."""

from __future__ import annotations

import numpy as np

from lib.clips import FPS, ClipLibrary
from lib.skeleton import Skeleton
from lib.stage import Stage, lock_feet, phase_to_left_strike, wave

STAFF = False
VIEW = dict(cell=(230, 150), scale=44, center_y=.85)
LEGS = {
    **{f"f{s}": ((f"front_leg_upper_{s}", f"front_leg_lower_{s}", f"front_leg_ankle_{s}"), f"front_leg_foot_{s}") for s in "lr"},
    **{f"b{s}": ((f"back_leg_upper_{s}", f"back_leg_lower_{s}", f"back_leg_ankle_{s}"), f"back_leg_toe_{s}") for s in "lr"},
}
SHUT = 21.0           # degrees that close the jaw from the open pose it was sculpted in


class Beast(Stage):
    def neck(self, low=0.0, yaw=0.0, roll=0.0, level=.75):
        """Lower (degrees) and turn the neck; level: how much the head undoes the pitch."""
        low, yaw, roll = (np.asarray(v, float) for v in (low, yaw, roll))
        for bone, part in (("spine_4", .50), ("spine_5", .50)):
            self.clip = self.clip.turn(bone, low * part, yaw * part, roll * part)
        self.clip = self.clip.turn("head", -low * level, yaw * .5, roll * .6)
        return self

    def jaw(self, open_=0.0):
        """0 shut, 1 as sculpted, 1.6 wide."""
        self.clip = self.clip.turn("mouth", SHUT * (1 - np.asarray(open_, float)), space="local")
        return self

    def trunk(self, pitch=0.0, yaw=0.0, roll=0.0):
        """Bend the back between the hips and the shoulders."""
        for bone in ("spine_1", "spine_2", "spine_3"):
            self.clip = self.clip.turn(bone, np.asarray(pitch, float) / 3, np.asarray(yaw, float) / 3, np.asarray(roll, float) / 3)
        return self

    def tail(self, pitch=0.0, yaw=0.0):
        for k, bone in enumerate(("tail_1", "tail_2", "tail_3", "tail_4")):
            self.clip = self.clip.turn(bone, np.asarray(pitch, float) / 4, np.asarray(yaw, float) / 4)
        return self

    def body(self, x=0.0, y=0.0, z=0.0, pitch=0.0, yaw=0.0, roll=0.0, feet=True):
        """Move the hips; the paws stay where they were unless feet is False."""
        keep = {k: (self.position(chain[2]), self.rotation(chain[2])) for k, (chain, _) in LEGS.items()}
        self.clip = self.clip.turn("hips", pitch, yaw, roll).move(x, y, z, bone="hips")
        if feet:
            self.paws(keep)
        return self

    def paws(self, keep):
        for k, (p, r) in keep.items():
            self.clip = self.clip.reach(LEGS[k][0], p, None, 1.0, r)
        return self

    def held(self, change):
        """Apply a change to the trunk while the paws stay put."""
        keep = {k: (self.position(chain[2]), self.rotation(chain[2])) for k, (chain, _) in LEGS.items()}
        change(self)
        return self.paws(keep)


def make(model, m2m, only=None):
    skel = model.skel
    lib = ClipLibrary(m2m / "fox/animations", skel, Skeleton.from_glb(m2m / "fox/model.glb"), hips="hips")
    clips, speeds, windows = {}, {}, {}


    def gait(name, seconds, height=.05):
        clip = phase_to_left_strike(lib(name, True), "front_leg_foot_l", height).retime(seconds)
        return lock_feet(clip, legs=LEGS, height=height, hips="hips")

    # Standing, breathing through the mouth, looking about without lifting the head.
    n = 108
    s = Beast(lib("idle", True).retime(n / FPS))
    breath = wave(n, 3)
    s.held(lambda b: b.trunk(pitch=5 + 1.4 * breath))
    s.neck(low=34 + 3 * wave(n, 1), yaw=9 * wave(n, 1, .25), roll=4 * wave(n, 1, .4)).jaw(.35 + .22 * breath).tail(pitch=-30, yaw=10 * wave(n, 1))
    clips["idle"] = s.clip

    n = 78
    t = np.arange(n + 1) / FPS
    s = Beast(lib("idle", True).cut(0, n / FPS).retime(n / FPS, loop=False))
    dip = s.curve([(0, 0), (.55, 1), (2.0, 1), (2.6, 0)])
    s.held(lambda b: b.trunk(pitch=5 + 15 * dip))
    s.neck(low=34 + 40 * dip + 4 * np.sin(t * 9) * dip, yaw=22 * np.sin(t * 2.6) * dip, level=.45).jaw(.30 + .14 * np.sin(t * 24) * dip).tail(pitch=-30)
    clips["sniff"] = s.clip

    body, v = gait("trot", .533)
    n = len(body)
    s = Beast(body).trunk(pitch=3).neck(low=36 + 4 * wave(n, 2, .1), level=.8).jaw(.45 + .12 * wave(n, 2)).tail(pitch=-22, yaw=8 * wave(n, 1))
    clips["trot"], speeds["trot"] = s.clip, v

    body, v = gait("run", .5, .09)
    n = len(body)
    s = Beast(body).neck(low=24 + 8 * wave(n, 1, .15), level=.85).jaw(.85 + .2 * wave(n, 1)).tail(pitch=-10 + 14 * wave(n, 1))
    clips["run"], speeds["run"] = s.clip, v

    # Circling: a slow walk, bent like a bow round the thing it is watching.
    body, v = gait("walk", .933)
    n = len(body)
    for side, sign in (("left", 1), ("right", -1)):
        source_ = body if sign > 0 else phase_to_left_strike(body.mirror(), "front_leg_foot_l", .05)
        s = Beast(source_).trunk(yaw=14 * sign, pitch=4).neck(low=44 + 3 * wave(n, 2), yaw=46 * sign, roll=-12 * sign, level=.7).jaw(.40 + .1 * wave(n, 2)).tail(pitch=-26, yaw=-18 * sign)
        clips[f"circle_{side}"], speeds[f"circle_{side}"] = s.clip, v

    stand = lib("idle").hold(0, .1, False)
    hold = lambda seconds: Beast.stand(skel, seconds, False, stand)

    # The tell: down in front, haunches up, lips back. 0.6 s, then it comes.
    s = hold(.6)
    n = len(s)
    t = np.arange(n) / FPS
    k = s.curve([(0, 0), (.28, 1), (.6, 1.1)])
    shake = np.sin(t * 62) * k
    s.body(y=-.16 * k, z=-.14 * k, pitch=9 * k).held(lambda b: b.trunk(pitch=5 + 13 * k, roll=.8 * shake))
    s.neck(low=34 + 16 * k, level=.95 + .1 * k).jaw(s.curve([(0, .35), (.2, .9), (.6, 1.15)]) + .05 * shake).tail(pitch=-30 + 34 * k)
    clips["growl_crouch"] = s.clip

    # The lunge: gathered, stretched, landing on the forepaws.
    leap = lib("run", True)
    stretch, gather = leap.hold(0, .1, False), leap.hold(len(leap) * .55, .1, False)
    s = hold(.6)
    low = s.curve([(0, 1), (.09, 1.15), (.17, 0), (.42, 0), (.50, .7), (.6, .1)])
    s.body(y=-.16 * low, z=-.12 * low, pitch=8 * low)
    a = s.curve([(0, 0), (.09, .55), (.17, 0)])
    b = s.curve([(0, 0), (.08, 0), (.20, 1), (.36, 1), (.47, 0)])
    s = Beast(s.clip.blend(gather, a).blend(stretch, b))
    s.body(y=s.curve([(0, 0), (.10, 0), (.25, .24), (.44, 0)]), z=s.curve([(0, 0), (.08, 0), (.24, .20), (.6, 0)]), pitch=s.curve([(0, 0), (.10, 0), (.22, -11), (.38, 9), (.46, 0)]), feet=False)
    s.neck(low=s.curve([(0, 50), (.12, 26), (.26, 2), (.40, 12), (.6, 34)]), level=.8).jaw(s.curve([(0, 1.15), (.22, 1.75), (.36, 1.6), (.42, .1), (.6, .3)])).tail(pitch=-5)
    clips["lunge"] = s.clip
    windows["lunge"] = [.18, .44]

    s = Beast(lib("bite"))
    snap = s.curve([(0, .4), (.16, 1.6), (.30, 1.65), (.37, .0), (.55, .1), (.83, .4)])
    s.neck(low=s.curve([(0, 34), (.2, 4), (.36, 30), (.83, 34)]), yaw=s.curve([(0, 0), (.36, 0), (.45, 24), (.55, -22), (.66, 14), (.83, 0)]), level=.7).jaw(snap).tail(pitch=-18)
    clips["bite"] = s.clip
    windows["bite"] = [.26, .40]

    # The howl: the long neck goes up like a crane.
    s = hold(2.8)
    t = np.arange(len(s)) / FPS
    k = s.curve([(0, 0), (.20, -.18), (.75, 1), (2.1, 1), (2.8, 0)])
    tremble = np.sin(t * 40) * np.clip(k, 0, 1)
    s.body(y=-.05 * k, z=-.08 * k, pitch=-5 * k).held(lambda b: b.trunk(pitch=5 - 17 * k))
    s.neck(low=34 - 92 * k + 1.0 * tremble, level=.42).jaw(s.curve([(0, .35), (.5, .3), (.85, 1.35), (2.0, 1.25), (2.3, .5), (2.8, .35)]) + .03 * tremble).tail(pitch=-30 - 10 * k)
    clips["howl"] = s.clip

    s = hold(.5)
    s.body(y=s.curve([(0, 0), (.09, -.12), (.5, 0)]), x=s.curve([(0, 0), (.09, -.10), (.5, 0)]), z=s.curve([(0, 0), (.09, -.14), (.5, 0)]), roll=s.curve([(0, 0), (.09, 9), (.5, 0)]))
    s.held(lambda b: b.trunk(yaw=s.curve([(0, 0), (.10, 22), (.5, 0)]), pitch=5))
    s.neck(low=s.curve([(0, 34), (.09, 8), (.24, 52), (.5, 34)]), yaw=s.curve([(0, 0), (.10, 48), (.5, 0)]), roll=s.curve([(0, 0), (.1, 25), (.5, 0)])).jaw(s.curve([(0, .4), (.08, 1.5), (.3, .6), (.5, .35)])).tail(pitch=-20)
    clips["hurt"] = s.clip

    s = Beast(lib("death").retime(1.7))
    s.jaw(s.curve([(0, .5), (.3, 1.6), (1.0, .9), (1.7, .75)])).tail(pitch=-12)
    clips["die"] = s.clip

    clips = {k: c for k, c in clips.items() if not only or k in only}
    return clips, {k: round(float(v), 3) for k, v in speeds.items()}, windows
