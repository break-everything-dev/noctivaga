"""Clips of the Silent One. It does not walk; the only thing that moves is the cloth."""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.clips import FPS, Clip
from lib.secondary import Chains
from lib.stage import keyed, wave

from .silent_one import BONES, CHAINS

STAFF = False
VIEW = dict(cell=(170, 230), scale=62, center_y=1.6)


def make(model, m2m=None, only=None):
    skel = model.skel
    names = [[f"cloak_{c}_{k + 1}" for k in range(BONES)] for c in range(CHAINS)]
    trunk = [("root", ("body", (0, 0, 0)), .20), ("body", "spine_top", .20), (("spine_top", (.2, .16, 0)), ("spine_top", (-.2, .16, 0)), .10)]
    shroud = Chains(skel, names, skel.tips, trunk, stiff=.05, drag=.11, gravity=7.0, spacing=.32, ring=True)
    clips = {}

    def still(seconds, loop):
        n = int(round(seconds * FPS)) + (0 if loop else 1)
        return Clip(skel, np.repeat(skel.rest_q[None], n, 0), np.repeat(skel.rest_t[None], n, 0), loop)

    # Gliding: a slow lean and sway, the shroud drawn out behind.
    n = 150
    c = still(n / FPS, True)
    c = c.turn("body", x=3.0 + .8 * wave(n, 1), z=1.0 * wave(n, 1, .25)).turn("spine_top", x=2.0, y=2.5 * wave(n, 1, .1)).turn("head", x=7 + 1.5 * wave(n, 2), y=4 * wave(n, 1, .35))
    clips["glide"] = shroud.bake(c, (0, 0, 1.1), flutter=.30)

    # It regards you: first the head, long after that the rest.
    c = still(4.2, False)
    m = len(c)
    look = keyed([(0, 0), (.5, 0), (1.9, 1), (4.2, 1)], m)
    follow = keyed([(0, 0), (1.5, 0), (3.6, 1), (4.2, 1)], m)
    c = c.turn("spine_top", y=20 * follow, x=1 + 3 * look).turn("head", y=34 * look - 8 * follow, x=9 * look, z=-7 * look)
    clips["turn"] = shroud.bake(c, (0, 0, .15), flutter=.8)

    # Something long lifts the cloth from inside and comes towards you.
    c = still(3.2, False)
    m = len(c)
    k = keyed([(0, 0), (1.7, 1), (2.6, 1.06), (3.2, 1)], m)
    c = c.turn("body", x=5 * k).turn("spine_top", x=6 * k, y=8 * k).turn("head", x=14 * k)
    rot, pos = c.fk()
    hand_rest = pos[:, skel.index["arm_3"]]
    ahead = np.array([.02, 2.28, 1.28])
    goal = hand_rest * (1 - k[:, None]) + ahead * k[:, None] + np.array([0, .22, 0]) * np.sin(np.pi * np.clip(k, 0, 1))[:, None]
    # The arm is longer than an arm should be: its bones stretch with the reach.
    shoulder = pos[:, skel.index["arm_1"]]
    elbow = shoulder * .45 + goal * .55 + np.array([-.10, .06, 0]) * k[:, None]
    elbow = pos[:, skel.index["arm_2"]] * (1 - k[:, None]) + elbow * k[:, None]
    for bone, target in (("arm_2", elbow), ("arm_3", goal)):
        i = skel.index[bone]
        rot, pos = c.fk()
        p = skel.parents[i]
        c.t[:, i] = quat.rotate(quat.inv(rot[:, p]), target - pos[:, p])
    clips["reach"] = shroud.bake(c, (0, 0, .5), flutter=.6)

    clips = {name: clip for name, clip in clips.items() if not only or name in only}
    return clips, {"glide": 1.1}, {"reach": [1.5, 2.6]}
