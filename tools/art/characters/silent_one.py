"""The Silent One: something very tall under a grey shroud that shows neither foot nor face.

The cloth is really draped over a hidden figure and then hangs on a ring of
bones, cloak_<chain>_<n>, so that it can stream, sway and settle.
"""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.cloth import Drape, drape
from lib.model import Model
from lib.noise import fbm, smoothstep
from lib.paint import mix
from lib.sdf import Sculpt, capsule, ellipsoid, loft
from lib.skeleton import Skeleton

from .human import ramp, reduce

CHAINS = 10
JOINTS = (.215, .36, .50, .64, .78, .90, 1.0)       # down the cloth, 0 at the crown, 1 at the hem
BONES = len(JOINTS) - 1


def skeleton(m2m=None):
    """Everything but the shroud's own bones, which the drape decides."""
    skel = Skeleton(["root"], [-1], np.zeros((1, 3)), np.array([[0, 0, 0, 1.0]]))
    skel.add("body", "root", (0, 1.10, -.02), (0, 1, 0), (0, 0, 1))
    skel.add("spine_top", "body", (0, 2.20, -.03), (0, 1, 0), (0, 0, 1))
    skel.add("head", "spine_top", (0, 2.62, .02), (0, 1, 0), (0, 0, 1))
    skel.add("arm_1", "spine_top", (-.23, 2.40, .0), (0, -1, .1), (0, 0, 1))
    skel.add("arm_2", "arm_1", (-.26, 1.90, .08), (.4, -.1, 1), (0, 1, 0))
    skel.add("arm_3", "arm_2", (-.10, 1.84, .30), (.4, -.1, 1), (0, 1, 0))
    return skel


def figure():
    """What is underneath. Nobody ever sees it."""
    s = Sculpt()
    s.add(ellipsoid((0, 2.900, .050), (.135, .215, .175), quat.euler(x=14)))
    s.add(ellipsoid((0, 2.800, .130), (.080, .120, .100)), .06)
    s.add(loft([(0, 2.62, .01), (0, 2.42, -.03), (0, 2.0, -.03), (0, 1.3, -.02), (0, .5, -.02), (0, .02, -.02)], [.10, .20, .235, .215, .25, .27],
               [.09, .13, .165, .16, .18, .20], [.10, .13, .165, .17, .20, .25], up=(0, 0, 1)), .08)
    s.add(capsule((.10, 2.46, -.02), (.245, 2.40, -.02), .085, .080), .08, True)
    s.add(capsule((.255, 2.38, -.02), (.285, 1.92, .06), .070, .060), .06, True)
    s.add(capsule((.285, 1.90, .06), (.05, 1.84, .27), .055, .045), .05, True)
    return s


def build(skel):
    model = Model("silent_one", skel)
    body = reduce(*figure().mesh(.022), 5200)
    ground = np.array([[-9, 0, -9], [9, 0, -9], [9, 0, 9], [-9, 0, 9.0]]), np.array([[0, 2, 1], [0, 3, 2]])

    nu, nv = 132, 74
    u, v = np.meshgrid(np.arange(nu) / nu, np.linspace(0, 1, nv), indexing="ij")
    a = 2 * np.pi * u + np.pi                                                     # the seam runs down the back
    down = v * 3.72
    # Start as a wide bell just clear of the figure, already lightly pleated.
    height = 3.16 - np.where(down < .20, .06 * (down / .20) ** 2, .06 + (down - .20) * .93)
    wide = np.interp(down, [0, .06, .20, .45, .75, 1.2, 2.2, 3.72], [.004, .07, .185, .245, .43, .50, .60, .80])
    pleat = 1 + .10 * ramp(down, .5, 1.6) * np.sin(a * 11 + 1.3 * np.sin(a * 2)) + .05 * ramp(down, .3, 1.0) * np.sin(a * 19 + 2)
    start = np.stack([np.sin(a) * wide * pleat, np.maximum(height, .03), .055 * (1 - ramp(down, .3, .9)) + np.cos(a) * wide * pleat * 1.02 - .10 * ramp(down, 2.2, 3.7)], -1)
    pinned = np.zeros((nu, nv), bool)
    pinned[:, :2] = True
    settled = drape(start, pinned, [body, ground], frames=85, mass=.55, stiffness=26, bend=1.6, thickness=.014, friction=6, quality=6, closed=True)
    settled[..., 1] = np.maximum(settled[..., 1], .006)
    sheet = Drape(settled, .7, closed=True)

    for c in range(CHAINS):
        points = sheet.at(np.full(len(JOINTS), (c + .5) / CHAINS), np.array(JOINTS))
        for k in range(BONES):
            parent = "spine_top" if k == 0 else f"cloak_{c}_{k}"
            skel.add(f"cloak_{c}_{k + 1}", parent, points[k], points[k + 1] - points[k], (0, 0, -1) if abs(points[k][0]) > .02 else (1, 0, 0))
    skel.tips = np.array([sheet.at(np.array([(c + .5) / CHAINS]), np.array([1.0]))[0] for c in range(CHAINS)])

    test = np.linspace(0, 1, 40), np.full(40, .3)
    inward = np.sum(sheet.normal(*test) * (sheet.at(*test) - (0, 2.2, -.02)) * (1, 0, 1)) < 0
    part = sheet.sheet("shroud", 97, 56, 0, "shroud", flip=bool(inward), single=True)
    part.weights = weights(skel, part)
    model.add(part)
    return model


def weights(skel, part):
    u, v, p = part.st[:, 0], part.st[:, 1], part.verts
    w = np.zeros((len(u), len(skel.names)))
    held = 1 - ramp(v, JOINTS[0] - .05, JOINTS[0] + .07)
    head = 1 - ramp(v, .105, .175)
    w[:, skel.index["head"]] = head
    w[:, skel.index["spine_top"]] = held * (1 - head)
    c = u * CHAINS - .5
    s = np.interp(v, JOINTS, range(len(JOINTS)))
    for i in range(CHAINS):
        gap = np.abs((c - i + CHAINS / 2) % CHAINS - CHAINS / 2)
        across = np.clip(1 - gap, 0, 1)
        for k in range(BONES):
            lower = ramp(s, k - .3, k + .3) if k else 1.0
            upper = 1 - ramp(s, k + .7, k + 1.3) if k < BONES - 1 else 1.0
            w[:, skel.index[f"cloak_{i}_{k + 1}"]] = (1 - held) * across * lower * upper
    # A long arm sleeps under the cloth on its right side; only `reach` shows it.
    _, pos = skel.rest_global()
    for bone, size, strength in (("arm_2", .17, .55), ("arm_3", .20, .95)):
        d = np.linalg.norm((p - pos[skel.index[bone]]) * (1, .8, 1), axis=1)
        pull = strength * np.exp(-(d / size) ** 2) * ramp(p[:, 2], -.05, .12)
        w *= (1 - pull)[:, None]
        w[:, skel.index[bone]] += pull
    return w / w.sum(1, keepdims=True)


def shroud(s):
    """Old grey linen, damp-stained from the ground upwards."""
    u, v = s.st[:, 0], s.st[:, 1]
    p = s.p
    big, mid, fine = fbm(p, .35, 4, seed=1), fbm(p, .06, 3, seed=2), fbm(p, .008, 2, seed=3)
    warp, weft = np.sin(u * 2 * np.pi * 1500), np.sin(v * 2 * np.pi * 1700)
    s.height += .00016 * warp * weft + .00035 * fine + .0014 * mid
    runs = fbm(np.stack([u * 60, v * 2.2, 0 * u], 1), 1.0, 3, seed=5)
    color = np.tile((.205, .205, .212), (len(u), 1)) * (1 + .20 * big + .12 * runs + .07 * fine)[:, None]
    damp = smoothstep(.74, 1.0, v + .16 * big + .07 * runs)
    color = mix(color, (.050, .047, .046), .85 * damp)
    # Where a face should be the cloth has only ever been darker.
    front = smoothstep(.35, .95, s.n[:, 2]) * np.exp(-(((p[:, 1] - 2.80) / .17) ** 2 + (p[:, 0] / .095) ** 2))
    color = mix(color, (.028, .028, .032), .62 * front)
    color *= (1 - .45 * s.cavity)[:, None]
    s.color = mix(color, (.30, .30, .31), .35 * np.clip(s.edge, 0, 1) * (1 - damp))
    s.rough = np.clip(.86 + .06 * fine - .10 * damp, .5, 1)


SHADERS = {"shroud": shroud}
MATERIALS = {"main": dict(metallic=0.0, double_sided=True)}
TEXTURES = dict(size=2048, reach=.6, edge=.015, cavity=.05)


def motion(model, m2m):
    from . import silent_one_motion

    return silent_one_motion.make(model, m2m)
