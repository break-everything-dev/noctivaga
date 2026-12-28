"""Clips of the Master Monstruwacan: small, slow, exact movements round a staff that takes his weight."""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.clips import FPS, ClipLibrary
from lib.human_rig import NAMES, source
from lib.secondary import Chains
from lib.stage import Stage, gait, wave

from .naani_motion import SHUT, body_capsules

STAFF = False
VIEW = dict(cell=(150, 185), scale=84, center_y=.88)
FOOT = -1.055 * .965         # the staff's foot from the hand that holds it


def make(model, m2m, only=None):
    skel = model.skel
    lib = ClipLibrary(m2m / "human/animations", skel, source(m2m), NAMES)
    _, pos = skel.rest_global()
    end = lambda c: 2 * pos[skel.index[c[-1]]] - pos[skel.index[c[-2]]]
    trunk, limbs = body_capsules(.095, .150)
    robe = [[f"cloak_skirt_{c}_{k + 1}" for k in range(4)] for c in range(8)]
    cape = [[f"cloak_{c}_{k}" for k in (1, 2, 3, 4)] for c in "abcde"]
    arms = [(f"upperarm_{s}", f"lowerarm_{s}", .075) for s in "lr"] + [(f"lowerarm_{s}", f"wrist_{s}", .070) for s in "lr"]
    cloths = [Chains(skel, robe, [end(c) for c in robe], limbs, stiff=.08, drag=.14, spacing=.30, ring=True),
              Chains(skel, cape, [end(c) for c in cape], trunk + [(a, b, r + .05) for a, b, r in limbs] + arms, stiff=.05, drag=.13, spacing=.30)]
    still = lib("idle-subtle").hold(0, .1, False)
    clips, speeds = {}, {}

    def add(name, stage, speed=0.0):
        if speed:
            speeds[name] = round(float(speed), 3)
        clips[name] = (stage.clip, speed)

    def old(stage, bend=15.0):
        """The set of his back."""
        return stage.spine(pitch=bend, share=(.2, .3, .5)).head(pitch=-bend * .55)

    def lean(stage, at=(-.27, .30), tilt=(.03, -.04), weight=1.0):
        axis = quat.normalize(np.array([tilt[0], 1.0, tilt[1]]))
        stage.grasp("r", np.array([at[0], 0, at[1]]) - axis * FOOT, axis, palm=(1, 0, -.25), slide=0.0, weight=weight, elbow=(-.7, -1, -.4))
        return stage.fingers("r", 1)

    def lids(stage, blinks, closed=.12):
        t = np.arange(len(stage)) / FPS
        shut = np.broadcast_to(np.asarray(closed, float), t.shape).copy()
        for at in blinks:
            shut = np.maximum(shut, np.exp(-(((t - at) / .07) ** 2)))
        for side in "lr":
            stage.clip = stage.clip.turn(f"eyelid_{side}", SHUT * shut, space="local")
        return stage

    def rest_left(stage, w=1.0):
        """The left hand lies on the girdle."""
        stage.grasp("l", np.array([.075, 1.045, .185]), (-.95, .25, .1), palm=(-.1, -.15, -1.0), weight=w, elbow=(1, -.5, -.3))
        return stage.fingers("l", .30)

    n = 150
    s = old(Stage(lib("idle-subtle", True).retime(n / FPS)), 15 + .9 * wave(n, 1)).head(yaw=5 * wave(n, 1, .2), pitch=1.5 * wave(n, 2))
    add("idle", lids(rest_left(lean(s)), (1.4, 3.9)))

    def talk(seconds, keys, nods, sway):
        s = Stage.stand(skel, seconds, True, still)
        n = len(s)
        old(s, 15 + sway * wave(n, 1)).head(pitch=s.curve(nods[0]), yaw=s.curve(nods[1]))
        lean(rest_left(s))
        at, axis, palm, curl = (s.curve([(t, row[k]) for t, *row in keys]) for k in range(4))
        s.grasp("l", at, axis, palm=palm, elbow=(1, -.8, -.4))
        return lids(s.fingers("l", curl, thumb=.2, spread=.8), (.9, 2.7))

    girdle = ((.075, 1.045, .185), (-.95, .25, .1), (-.1, -.15, -1.0), .30)
    add("talk_1", talk(4.4, [(0, *girdle), (.7, (.20, 1.15, .40), (-.2, .45, .85), (-.7, .75, .1), .18), (1.3, (.25, 1.18, .42), (0, .35, .95), (-.55, .85, 0), .12),
                             (1.8, (.21, 1.12, .43), (-.1, .3, .95), (-.6, .8, 0), .18), (2.5, (.27, 1.20, .40), (.1, .4, .9), (-.45, .9, 0), .10), (3.3, (.18, 1.12, .36), (-.4, .4, .8), (-.6, .6, -.2), .22),
                             (4.1, *girdle)], ([(0, 0), (1.3, 4), (1.8, -2), (2.6, 5), (3.4, 0)], [(0, 0), (1.2, 8), (2.8, -6)]), 1.2))
    add("talk_2", talk(5.2, [(0, *girdle), (.9, (.10, 1.36, .30), (-.7, .7, .1), (-.2, -.1, -1.0), .45), (1.9, (.10, 1.38, .29), (-.7, .7, .1), (-.2, -.1, -1.0), .50),
                             (2.7, (.30, 1.22, .34), (.2, .75, .6), (-.7, .1, .7), .10), (3.6, (.32, 1.20, .36), (.25, .7, .6), (-.7, .2, .7), .10), (4.8, *girdle)],
                       ([(0, 0), (1.0, 7), (1.9, 8), (2.8, -4), (4.4, 0)], [(0, 0), (1.0, -7), (2.8, 9), (4.6, 0)]), 1.6))

    s = Stage.stand(skel, 3.0, False, still)
    k = s.curve([(0, 0), (.8, 1), (2.2, 1), (3.0, 0)])
    old(s, 15 - 7 * k).spine(yaw=16 * k, level_head=.2).head(yaw=8 * k)
    lean(rest_left(s))
    out = np.stack([.075 + .30 * k, 1.045 + .37 * k, .185 + .43 * k], 1)
    s.grasp("l", out, np.array([-.95, .25, .1]) * (1 - k[:, None]) + np.array([-.80, .55, .1]) * k[:, None], palm=np.array([-.1, -.15, -1.0]) * (1 - k[:, None]) + np.array([-.35, -.90, .1]) * k[:, None],
            elbow=(.7, -1, 0))
    s.fingers("l", .30 + .40 * k).fingers("l", .30 - .24 * k, only=("index",))
    add("point", lids(s, (1.9,)))

    body, v = gait(lib("walk-cautious", True).blend(lib("walk-formal", True), .4), 1.267, scale=1.15, lift=.7)
    s = old(Stage(body), 17)
    n = len(s)
    # The staff goes forward with the left foot and stands while he passes it.
    k = np.arange(n) / n
    stand = np.interp(k, [0, .06, .62, 1.0], [.46, .46, .46 - v * .56 * n / FPS, .46])
    lift = .075 * np.clip(np.sin(np.pi * np.clip((k - .62) / .38, 0, 1)), 0, 1)
    foot = np.stack([np.full(n, -.30), lift, stand], 1)
    hand = np.stack([np.full(n, -.265), np.full(n, 1.02), .27 + .30 * (stand - stand.mean())], 1)
    axis = quat.normalize(hand - foot)
    s.grasp("r", foot - axis * FOOT, axis, palm=(1, 0, -.2), slide=0.0, elbow=(-.7, -1, -.4)).fingers("r", 1)
    add("walk", lids(rest_left(s), (.8,)), v)

    s = Stage.stand(skel, 2.8, False, still)
    k = s.curve([(0, 0), (1.0, 1), (1.8, 1), (2.8, 0)])
    s.hips(z=-.06 * k, pitch=9 * k)
    old(s, 15 + 20 * k).head(pitch=20 * k)
    lean(s)
    s.grasp("l", s.position("spine_top") + (.02, -.02, .215), (-.75, .65, 0), palm=(-.1, 0, -1), weight=k, elbow=(1, -.7, 0)).fingers("l", .30)
    add("bow", lids(s, (), .12 + .7 * k))

    # Grief: he only seems to grow smaller, and holds on to the staff with both hands.
    n = 180
    s = Stage.stand(skel, n / FPS, True, still)
    shake = wave(n, 2) * .6 + wave(n, 5) * .25
    s.hips(y=-.035, z=-.02)
    old(s, 29 + 1.0 * shake).head(pitch=24 + 1.5 * shake, roll=3 * wave(n, 1))
    axis = quat.normalize(np.array([.10, 1.0, -.06]))
    top = np.array([-.10, 0, .36]) - axis * FOOT
    s.grasp("r", top, axis, palm=(.8, 0, -.6), slide=0.0, elbow=(-1, -.6, -.2)).fingers("r", 1)
    s.grasp("l", top + axis * .095, axis, palm=(-.75, 0, -.65), elbow=(1, -.6, -.2)).fingers("l", 1)
    add("grieve", lids(s, (), .85))

    done = {}
    for name, (clip, v) in clips.items():
        if only and name not in only:
            continue
        for chains in cloths:
            clip = chains.bake(clip, (0, 0, v), flutter=.3)
        done[name] = clip
    return done, speeds, {}
