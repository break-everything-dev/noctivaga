"""Naani and Mirdath are one woman: the same body, face and hands, two lives of clothes and hair."""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.noise import fbm
from lib.sdf import Sculpt, capsule, catmull, ellipsoid, half_space, loft, tube

from . import face, human
from .human import ramp, sculpt_part

UP = (0, 1, 0)
LOOK = face.Look()
TORSO = dict(points=human.TORSO["points"], across=[.150, .156, .122, .106, .118, .134, .122, .055], front=[.076, .084, .072, .068, .080, .084, .066, .046],
             back=[.096, .106, .078, .066, .076, .086, .076, .050], up=(0, 0, 1))
UPPER_ARM = dict(points=human.UPPER_ARM["points"], across=[.046, .043, .039, .035], front=[.046, .043, .039, .035], up=UP)
FOREARM = dict(points=human.FOREARM["points"], across=[.035, .039, .032, .024], front=[.035, .037, .029, .021], up=UP)
THIGH = dict(points=human.THIGH["points"], across=[.088, .084, .066, .050], front=[.084, .080, .066, .050], back=[.092, .086, .066, .048], up=(0, 0, 1))
SHIN = dict(points=human.SHIN["points"], across=[.049, .052, .038, .032], front=[.048, .043, .036, .034], back=[.047, .062, .042, .034], up=(0, 0, 1))


def proportions(p):
    """1.70 m, narrower shoulders, long legs."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    out = np.empty_like(p)
    slim = .024 * ramp(y, 1.20, 1.40) * np.clip(np.abs(x) / .17, 0, 1) * np.sign(x)
    crown = ramp(y, 1.50, 1.60)
    out[..., 0] = (x - slim) * (1 + .04 * crown * (np.abs(x) < .2))
    out[..., 1] = np.where(y < .93, y * 1.03, y + .028) + .04 * np.maximum(y - 1.57, 0)
    out[..., 2] = z * (1 + .04 * crown)
    return out * .910


def body_sculpt(grow=0.0, feet=True):
    s = Sculpt()
    s.add(human.limb_loft(TORSO, grow, power=2.15), 0)
    s.add(ellipsoid((.070, .885, -.048), (.074 + grow, .082, .070 + grow)), .045, True)
    s.add(ellipsoid((.060, 1.318, .052), (.050 + grow, .050, .044 + grow)), .045, True)
    s.add(capsule((0, 1.44, -.050), (0, 1.52, -.034), .050 + grow, .044 + grow), .03)
    s.add(capsule((.050, 1.436, -.058), (.170, 1.446, -.065), .040 + grow, .046 + grow), .05, True)
    s.add(human.limb_loft(UPPER_ARM, grow), .04, True)
    s.add(human.limb_loft(FOREARM, grow), .02, True)
    s.add(human.limb_loft(THIGH, grow), .035, True)
    s.add(human.limb_loft(SHIN, grow), .02, True)
    if feet:
        s.add(ellipsoid((.089, .052, -.055), (.034, .050, .042)), .02, True)
        s.add(loft([(.089, .070, -.03), (.090, .050, .05), (.091, .032, .12), (.092, .024, .185)], [.031, .036, .038, .024], [.040, .034, .022, .014], up=UP), .02, True)
        s.keep(((lambda p: -p[..., 1]), np.full(3, -9.0), np.full(3, 9.0)), .004)
    return s


def person(model, skel, suit_paint, look=LOOK, sleeves=.62):
    """Body, bare head and hands. Skin shows from the wrists; the suit covers the rest."""
    face.add_eyelids(skel)
    wrists = lambda x: np.abs(x) > .765
    suit = sculpt_part("suit", body_sculpt(), skel, suit_paint, 4200, .006, weight_radii=human.radii(), density=.8)
    keep = ~wrists(suit.verts[:, 0])[suit.faces].all(1)
    used, faces = np.unique(suit.faces[keep], return_inverse=True)
    suit.verts, suit.weights, suit.faces = suit.verts[used], suit.weights[used], faces.reshape(-1, 3)
    model.add(suit)
    hand = sculpt_part("hand_l", human.hand_sculpt(skel, .84), skel, "skin", 1000, .0030, weight_radii=human.radii(True), smooth=3, density=1.2)
    model.add(hand)
    model.add_mirrored(hand)
    head = sculpt_part("head", face.head_sculpt(look), skel, "skin", 3600, .0028, weight_radii={"head": .10, "neck_01": .05, "spine_top": .10}, smooth=8, density=4.0,
                       bounds=(np.array([-.13, 1.455, -.14]), np.array([.13, 1.845, .12])))
    over = head.verts[:, 1] > 1.59
    head.weights[over] = 0
    head.weights[over, skel.index["head"]] = 1
    model.add(head)
    for part in face.eyes(skel):
        model.add(part)
        model.add_mirrored(part)
    return suit


# -- hair -------------------------------------------------------------------

def hair_cap(knot=True):
    """Hair combed back from a middle parting in broad smooth locks, like a carved head."""
    s = Sculpt()
    cap = Sculpt().add(ellipsoid((0, 1.752, -.020), (.0835, .0915, .1010)), 0)
    cap.keep(half_space((0, 1.776, .050), (0, -.62, .78)), .012)
    cap.keep(half_space((0, 1.662, -.040), (0, -1, .30)), .014)
    s.merge(cap, 0)
    flow = []
    for k in range(9):
        # Each lock leaves the parting, sweeps over the temple and runs to the nape.
        a = k / 8
        start = np.array([.004, 1.8400 - .010 * a**2 - .004, .044 - .112 * a])
        bow = np.array([.052 + .010 * np.sin(np.pi * a), 1.800 - .004 * a, .052 - .120 * a])
        side = np.array([.0800, 1.735 - .010 * a, .026 - .094 * a])
        low = np.array([.0700 - .018 * a, 1.690 - .006 * a, -.030 - .060 * a])
        end = np.array([.0180, 1.668 - .004 * a, -.103 - .004 * a])
        s.add(tube([start, bow, side, low, end], [.0065, .0125, .0140, .0135, .0095], samples=24, flat=(1.0, .62), up=(.3, .2, .93)), .0045, True)
        flow.append(catmull([start, bow, side, low, end], 40))
    if knot:
        c = np.array([0, 1.664, -.124])
        for k, (r, thick) in enumerate(((.0310, .0150), (.0170, .0140))):
            a = np.linspace(0, 2 * np.pi * .97, 13) + k * 2.2
            ring = c + np.stack([np.cos(a) * r, np.sin(a) * r * .86, -.004 - .013 * k + 0 * a], 1)
            s.add(tube(ring, np.linspace(thick, thick * .85, 13), samples=36), .005)
        s.add(ellipsoid(c, (.034, .030, .024)), .006)
        # Strands that have come loose.
        for pts in ([(.060, 1.772, .058), (.078, 1.735, .058), (.076, 1.690, .052), (.070, 1.652, .050)],
                    [(.030, 1.660, -.108), (.036, 1.622, -.098), (.032, 1.585, -.090)], [(-.022, 1.658, -.112), (-.030, 1.618, -.106), (-.024, 1.578, -.100)],
                    [(-.058, 1.776, .056), (-.080, 1.738, .050), (-.080, 1.700, .040)]):
            s.add(tube(pts, np.linspace(.0042, .0016, len(pts)), samples=14), .003)
    s.displace(lambda p: .0012 * fbm(p * (1, .25, 1), .010, 2, seed=5))
    paths = np.vstack(flow)
    way = np.vstack([quat.normalize(np.gradient(f, axis=0)) for f in flow])

    def direction(p):
        from scipy.spatial import cKDTree

        q = np.concatenate([np.abs(p[:, :1]), p[:, 1:]], 1)
        _, i = cKDTree(paths).query(q)
        d = way[i].copy()
        d[:, 0] *= np.where(p[:, 0] < 0, -1, 1)
        return d

    return s, direction
