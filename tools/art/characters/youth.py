"""Corin, one of those who went before. Helm gone, brow bandaged, one shoulder bare of its plate."""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.model import Tube, plate
from lib.noise import fbm
from lib.paint import cloth, mix
from lib.sdf import Sculpt, ellipsoid, half_space, tube

from . import face, wanderer, watchman
from .human import sculpt_part

LOOK = face.Look(jaw=.004, nose=.001, brow=.0015, lips=.9, neck=.050, skin=(.33, .215, .165), hair=(.135, .060, .022), iris=(.07, .10, .13))
LOST = ("pauldron_0_l", "pauldron_1_l", "pauldron_2_l", "rerebrace_l", "couter_l", "fauld_2_r")


def hair_sculpt():
    """Short, thick, standing up out of the bandage: copper, so that he can be known again."""
    rng = np.random.default_rng(8)
    s = Sculpt()
    cap = Sculpt().add(ellipsoid((0, 1.757, -.016), (.0800, .0885, .0985)), 0)
    cap.keep(half_space((0, 1.772, .058), (0, -.55, .83)), .010).keep(half_space((0, 1.690, -.030), (0, -1, .35)), .012)
    s.merge(cap, 0)
    for _ in range(74):
        a, b = rng.uniform(-np.pi, np.pi), rng.uniform(.15, 1.0)
        d = np.array([np.sin(a) * b, np.sqrt(max(1 - b * b, 0)) + .12, np.cos(a) * b])
        root = np.array([0, 1.757, -.016]) + d * (.0775, .085, .095)
        if root[2] > .045 and root[1] < 1.795 or root[1] < 1.700:
            continue
        way = quat.normalize(d * .7 + (.35 * rng.normal(), .35, .45 + .25 * rng.normal()))
        s.add(tube([root, root + way * .020, root + way * .038 + (0, -.006, 0)], [.0115, .0085, .0020], samples=8), .005)
    return s


def build(skel):
    model = watchman.build(skel, helm=False, name="youth")
    gone = {i for i, p in enumerate(model.parts) if p.name in LOST}
    # A mirrored part shares its twin's texture space: when only the original is lost, the twin takes over.
    keep, moved = [], {}
    for i, part in enumerate(model.parts):
        if i in gone:
            continue
        if part.mirror_of is not None:
            part.mirror_of = None if part.mirror_of in gone else moved[part.mirror_of]
        moved[i] = len(keep)
        keep.append(part)
    model.parts = keep
    face.add_eyelids(skel)
    head = sculpt_part("head", face.head_sculpt(LOOK), skel, "skin", 3000, .0028, weight_radii={"head": .10, "neck_01": .05, "spine_top": .10}, smooth=8, density=3.4,
                       bounds=(np.array([-.13, 1.455, -.14]), np.array([.13, 1.845, .12])))
    over = head.verts[:, 1] > 1.59
    head.weights[over] = 0
    head.weights[over, skel.index["head"]] = 1
    model.add(head)
    for part in face.eyes(skel):
        model.add(part)
        model.add_mirrored(part)
    model.add(sculpt_part("hair", hair_sculpt(), skel, "hair", 1900, .0032, bones="head", density=2.0, bounds=(np.array([-.13, 1.62, -.15]), np.array([.13, 1.90, .12]))))
    band = Tube([(0, 1.7360, -.006), (0, 1.7530, -.008), (0, 1.7700, -.010)], [.0800, .0810, .0790], [.0880, .0890, .0850], [.0950, .0965, .0950], (0, .12, 1), 2.1)
    model.add(plate("bandage", lambda th, t: band(th, t, .0016 * np.sin(t * 14 + np.radians(th) * 1.5)), (-180, 180), (0, 1), 26, 7, .0035, paint="bandage", closed=True, lip=.006,
                    bones="head", inside=(0, 1.75, 0), density=2.6))
    return model


def bandage(s):
    cloth(s, (.44, .415, .37), weave=.0012, seed=121, coarse=1.1, faded=(.55, .53, .48))
    a = (s.p[:, 1] + .010 * np.arctan2(s.p[:, 0], s.p[:, 2]) / np.pi) / .0115 % 1
    s.height += .0010 * np.sin(np.pi * a) ** .5
    s.color *= (.6 + .4 * np.sin(np.pi * a) ** .4)[:, None]
    # Dried through over the left brow; old, brown, small.
    spot = np.exp(-(((s.p[:, 0] - .038) / .020) ** 2 + ((s.p[:, 1] - 1.752) / .012) ** 2)) * (s.p[:, 2] > 0) * (.8 + .5 * fbm(s.p, .01, 2))
    s.color = mix(s.color, (.085, .030, .020), np.clip(spot, 0, .85))


SHADERS = dict(watchman.SHADERS, skin=face.skin_shader(LOOK), eye=face.eye_shader(LOOK), hair=face.hair_shader(LOOK.hair, .5), bandage=bandage)
MATERIALS = watchman.MATERIALS


def proportions(p):
    return watchman.proportions(p) * .975


def bake_pose(model):
    return wanderer.bake_pose(model)


def motion(model, m2m):
    from . import watchman_motion

    return watchman_motion.make_youth(model, m2m)
