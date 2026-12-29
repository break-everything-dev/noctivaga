"""Naani and Mirdath are one woman: the same body, face and hands, two lives of clothes and hair."""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.model import spikes
from lib.noise import fbm
from lib.sdf import Sculpt, capsule, catmull, ellipsoid, half_space, loft, tube

from . import face, face_rig, human
from .human import ramp, sculpt_part

UP = (0, 1, 0)
HAIRLINE = (1.7595, .0515)
LOOK = face.Look(tired=.8, lips=.90, hairline=HAIRLINE)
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
    neck = .026 * ramp(y, 1.465, 1.605)
    out[..., 1] = np.where(y < .93, y * 1.03, y + .028) + .04 * np.maximum(y - 1.57, 0) - neck
    out[..., 2] = z * (1 + .04 * crown)
    # Small feet: drawn in about the ankles.
    foot = .15 * (1 - ramp(y, .09, .20))
    out[..., 2] -= foot * (z + .050)
    out[..., 0] -= foot * (x - .089 * np.sign(x))
    return out * .910


def body_sculpt(grow=0.0, feet=True):
    s = Sculpt()
    s.add(human.limb_loft(TORSO, grow, power=2.15), 0)
    s.add(ellipsoid((.070, .885, -.048), (.074 + grow, .082, .070 + grow)), .045, True)
    s.add(ellipsoid((.060, 1.318, .052), (.050 + grow, .050, .044 + grow)), .045, True)
    s.add(capsule((0, 1.440, -.050), (0, 1.484, -.044), .066 + grow, .049 + grow), .02)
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


def person(model, skel, suit_paint, sleeve, look=LOOK, chest=None, bounds=None):
    """Body, bare head and hands. Skin shows from the wrists; the suit covers the rest.
    Returns the points of the whole body and their weights, for the clothes to borrow.

    sleeve: how far along the arm the dress covers her. chest, bounds: for an open neckline, see face_rig.add_head. The suit then ends under the dress.
    """
    face_rig.add_bones(skel, look)
    wrists = lambda x: np.abs(x) > .765
    suit = sculpt_part("suit", body_sculpt(), skel, suit_paint, 4200, .006, weight_radii=human.radii(), density=.8)
    body = suit.verts, suit.weights
    x, y = np.abs(suit.verts[:, 0]), suit.verts[:, 1]
    # Nothing lies under the dress that could show through it; at the neckline the suit stays, or her skin takes over.
    covered = (y > 1.10) & (x < sleeve) & ((x > .115) | (y < 1.38))
    bare = wrists(x) | (y > (1.487 if chest is None else 1.405)) & (x < .20)
    # The arm has long triangles: those that reach out from under the sleeve must stay.
    keep = ~bare[suit.faces].any(1) & ~covered[suit.faces].all(1)
    used, faces = np.unique(suit.faces[keep], return_inverse=True)
    suit.verts, suit.weights, suit.faces = suit.verts[used], suit.weights[used], faces.reshape(-1, 3)
    model.add(suit)
    hand = sculpt_part("hand_l", human.hand_sculpt(skel, .84), skel, "skin", 1000, .0030, weight_radii=human.radii(True), smooth=3, density=1.2)
    model.add(hand)
    model.add_mirrored(hand)
    face_rig.add_head(model, skel, look, triangles=6000 if chest is None else 8400, bounds=bounds or face_rig.BOUNDS, chest=chest, body=body)
    return body


# -- hair -------------------------------------------------------------------

def wisps(skel, count=34):
    """Short fine hairs that break the edge at the forehead and temples."""
    rng = np.random.default_rng(11)
    a, b, r, bend = [], [], [], []
    for u in np.linspace(-1, 1, count):
        j = rng.normal(0, 1, 5)
        y = 1.8010 - .050 * abs(u) ** 1.9
        z = HAIRLINE[1] + .66 / .75 * (y - HAIRLINE[0])
        x = u * .060
        root = np.array([x, y + .003, z - .004])
        size = .009 + .005 * abs(j[0]) * (.6 + abs(u))
        way = quat.normalize(np.array([np.sign(u + .001) * (.55 + .3 * abs(u)) + .25 * j[1], -.62 - .35 * abs(u), .26 - .30 * abs(u)]))
        a.append(root)
        b.append(root + way * size)
        r.append(.00085)
        bend.append(np.array([0, .25, .35]) * size * .35)
    return spikes("wisps", a, b, r, "hair", bend, sides=3, rows=3, bones="head", density=1.0)


def hair_cap(knot=True):
    """Hair combed back from a middle parting in broad smooth locks, like a carved head."""
    s = Sculpt()
    cap = Sculpt().add(ellipsoid((0, 1.752, -.020), (.0835, .0915, .1010)), 0)
    cap.keep(half_space((0, *HAIRLINE), (0, -.66, .75)), .010)
    cap.keep(half_space((0, 1.662, -.040), (0, -1, .30)), .014)
    s.merge(cap, 0)
    flow = []
    for k in range(9):
        # Each lock leaves the parting, sweeps over the temple and runs to the nape.
        a = k / 8
        start = np.array([.003, 1.8310 - .034 * (a - .45) ** 2, .038 - .108 * a])
        bow = np.array([.050 + .008 * np.sin(np.pi * a), 1.7990 - .002 * a, .041 - .108 * a])
        side = np.array([.0785, 1.738 - .010 * a, .020 - .090 * a])
        low = np.array([.0700 - .018 * a, 1.690 - .006 * a, -.030 - .060 * a])
        end = np.array([.0180, 1.668 - .004 * a, -.103 - .004 * a])
        s.add(tube([start, bow, side, low, end], [.0050, .0115, .0130, .0130, .0095], samples=24, flat=(1.0, .55), up=(.45, .75, .48)), .0032, True)
        flow.append(catmull([start, bow, side, low, end], 40))
    if knot:
        c = np.array([0, 1.664, -.124])
        for k, (r, thick) in enumerate(((.0310, .0150), (.0170, .0140))):
            a = np.linspace(0, 2 * np.pi * .97, 13) + k * 2.2
            ring = c + np.stack([np.cos(a) * r, np.sin(a) * r * .86, -.004 - .013 * k + 0 * a], 1)
            s.add(tube(ring, np.linspace(thick, thick * .85, 13), samples=36), .005)
        s.add(ellipsoid(c, (.034, .030, .024)), .006)
        # Strands that have come loose.
        for pts in ([(.050, 1.792, .034), (.072, 1.758, .056), (.0765, 1.718, .054), (.0705, 1.680, .050), (.0735, 1.646, .052)],
                    [(.030, 1.660, -.108), (.036, 1.622, -.098), (.032, 1.585, -.090)], [(-.022, 1.658, -.112), (-.030, 1.618, -.106), (-.024, 1.578, -.100)],
                    [(-.050, 1.792, .032), (-.073, 1.755, .053), (-.0775, 1.718, .046), (-.0725, 1.690, .042)]):
            s.add(tube(pts, np.linspace(.0036, .0010, len(pts)), samples=18), .004)
    s.displace(lambda p: .0012 * fbm(p * (1, .25, 1), .010, 2, seed=5))
    return s, face.flow_field(flow, mirrored=True)
