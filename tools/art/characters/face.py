"""Sculpted heads: calm, simplified faces in the manner of old stone figures.

Coordinates are metres on the Mesh2Motion rest pose; the head's middle is near
(0, 1.72, 0). Options shift the same construction between a young woman, an old
man and a youth.
"""

from __future__ import annotations

from dataclasses import dataclass

import numpy as np

from lib import quat
from lib.model import Part, grid_faces
from lib.noise import fbm, smoothstep
from lib.paint import mix
from lib.sdf import Sculpt, capsule, ellipsoid, half_space, tube

from .human import trapezius

UP = (0, 1, 0)
EYE = np.array([.0312, 1.7115, .0585])
EYE_R = .0136


@dataclass
class Look:
    """What makes one face differ from another; lengths are offsets in metres."""

    jaw: float = 0.0            # wider and squarer
    chin: float = 0.0           # longer
    cheek: float = 0.0          # negative hollows them
    nose: float = 0.0           # larger
    brow: float = 0.0           # heavier
    lips: float = 1.0           # fullness
    neck: float = .042
    skin: tuple = (.36, .235, .175)
    lip_colour: tuple = (.25, .105, .088)
    hair: tuple = (.020, .014, .011)
    iris: tuple = (.085, .105, .095)
    age: float = 0.0            # 0..1 wrinkles
    tired: float = 0.0          # 0..1 shadows under the eyes
    smile: float = 0.0          # metres the corners of the mouth rise
    trapezius: bool = True      # False under a gorget, which leaves no room for it
    hairline: tuple = ()        # (y, z) of the plane where the hair begins, to soften its edge


# The Wanderer, in and out of his armour.
WANDERER = Look(jaw=.0040, chin=.0015, nose=.0018, brow=.0020, lips=.80, neck=.054, tired=.55, smile=.0004, skin=(.350, .228, .168), lip_colour=(.235, .118, .095),
                hair=(.046, .031, .021), iris=(.075, .062, .040))


def lip_line(look, x):
    """Height of the line between the lips: sculpted, painted and cut in the same place."""
    return 1.6450 - look.chin * .35 + (.0016 + look.smile) * (np.abs(x) / .0245) ** 2


def head_sculpt(look):
    s = Sculpt()
    w, c, n, f, up = look.jaw, look.chin, look.nose, look.lips, look.smile
    s.add(ellipsoid((0, 1.7440, -.0150), (.0735, .0880, .0920)))                                      # skull
    s.add(ellipsoid((0, 1.7230, .0080), (.0655, .0850, .0735)), .030)                                 # brow to cheeks
    s.add(ellipsoid((0, 1.6600 - c * .4, .0170), (.0540 + w * .6, .0545 + c * .5, .0605)), .036)      # lower face
    s.add(tube([(.0585, 1.6960, -.0130), (.0520 + w * .7, 1.6560, -.0010), (.0365 + w, 1.6270 - c * .7, .0250), (.0160 + w * .6, 1.6150 - c, .0470), (0, 1.6130 - c, .0510)],
               [.0095, .0100 + w * .3, .0100 + w * .3, .0100, .0100], samples=30), .034, True)                          # jaw
    s.add(ellipsoid((.0440, 1.6890, .0415), (.0190, .0155, .0215)), .040, True)                       # cheek bones
    if look.cheek:
        s.cut(ellipsoid((.0530, 1.6560, .0460), (.0150 - look.cheek, .0200, .0180)), .024, True)
    # The brow runs in one clean line into the side of the nose.
    b = look.brow
    s.add(tube([(.0050, 1.7080, .0745), (.0095, 1.7225, .0745), (.0230, 1.7320, .0700 + b), (.0420, 1.7310, .0560 + b), (.0560, 1.7220, .0360)],
               [.0055, .0062, .0070 + b * .4, .0068 + b * .4, .0045], samples=24), .012, True)
    s.add(tube([(0, 1.7260, .0735), (0, 1.7090, .0790 + n * .5), (0, 1.6880, .0880 + n), (0, 1.6740 - n * .3, .0905 + n)], [.0078, .0074, .0080, .0086 + n * .3], samples=18), .013)
    s.add(ellipsoid((.0098 + n * .3, 1.6715 - n * .3, .0772 + n * .5), (.0064, .0060, .0088)), .008, True)   # wings
    s.cut(ellipsoid((.0062, 1.6640 - n * .3, .0805 + n * .6), (.0036, .0026, .0055)), .004, True)
    s.cut(ellipsoid(EYE + (.0005, .0010, .0180), (.0205, .0118, .0125)), .013, True)                  # sockets
    lid = Sculpt().add(ellipsoid(EYE, (EYE_R + .0013,) * 3), 0)
    lower = Sculpt().merge(lid, 0).keep(half_space(EYE + (0, -.0050, 0), (0, 1, .10)))
    upper = Sculpt().merge(lid, 0).keep(half_space(EYE + (0, .0102, 0), (0, -1, 0)))
    for piece in (lower, upper):
        s.add((piece.__call__, EYE - EYE_R - .004, EYE + EYE_R + .004), .0055, True)
    # Mouth: two soft forms parted by a line that lifts a little at the corners.
    m = 1.6450 - c * .35
    s.add(ellipsoid((0, m + .0010, .0600), (.0330, .0215, .0215)), .026)
    s.add(tube([(0, m + .0042, .0775), (.0060, m + .0056, .0772), (.0145, m + .0040 + up * .3, .0738), (.0240 + up * .6, m + .0014 + up, .0668)], [.0038 * f, .0044 * f, .0032 * f, .0010], samples=18), .0055, True)
    s.add(tube([(0, m - .0054, .0768), (.0090, m - .0050, .0754), (.0170, m - .0024 + up * .4, .0712), (.0235 + up * .6, m + .0008 + up, .0668)], [.0058 * f, .0055 * f, .0036 * f, .0010], samples=18), .0055, True)
    s.cut(tube([(x, lip_line(look, x), z) for x, z in ((0, .0824), (.0060, .0814), (.0130, .0783))], [.0010, .0009, .0002], samples=14), .0024, True)
    s.cut(ellipsoid((0, m + .0140, .0835), (.0022, .0050, .0026)), .007)                              # philtrum
    s.cut(ellipsoid((0, m - .0170, .0770), (.0130, .0024, .0040)), .014)
    s.add(ellipsoid((0, 1.6130 - c, .0510), (.0150 + w * .5, .0120, .0125)), .022)                    # chin
    ear(s)
    s.add(capsule((0, 1.4550, -.0480), (0, 1.6600, -.0200), look.neck, look.neck - .001), .030)
    s.add(capsule((0, 1.4350, -.0500), (0, 1.5000, -.0420), look.neck + .021, look.neck), .030)
    if look.trapezius:
        s.add(trapezius(), .030, True)
    s.add(tube([(.0480, 1.6560, -.0300), (.0290, 1.5600, .0000), (.0100, 1.4820, .0060)], [.0060, .0070, .0040], samples=12), .030, True)     # neck cords
    if look.age:
        a = look.age
        s.displace(lambda p: -.0022 * a * furrows(p))
    return s


def ear(s):
    s.add(ellipsoid((.0720, 1.7000, -.0150), (.0060, .0290, .0170), quat.euler(x=-12, y=22)), .005, True)
    s.cut(ellipsoid((.0790, 1.7030, -.0120), (.0050, .0180, .0095), quat.euler(x=-12, y=22)), .004, True)
    s.add(ellipsoid((.0745, 1.6990, -.0060), (.0035, .0070, .0040)), .003, True)


def furrows(p):
    """Lines of age: forehead, eye corners, from the nose to the mouth, cheeks."""
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    wob = .0016 * fbm(p, .02, 2, seed=4)
    front = smoothstep(.02, .05, z)
    brow = sum(np.exp(-((y - h - wob - .10 * x * x) / .0011) ** 2) for h in (1.752, 1.762, 1.7725)) * (1 - smoothstep(.030, .048, x)) * front
    side = np.hypot(x - .0440, y - 1.7120)
    ray = np.exp(-((np.abs(((y - 1.7120) - .0) / np.maximum(x - .040, .004)) * 1.8 % 1 - .5) / .16) ** 2) * smoothstep(.0, .006, side) * (1 - smoothstep(.014, .022, side)) * (x > .044)
    fold = np.exp(-((x - (.0155 + (1.6760 - y) * .42) - wob) / .0026) ** 2) * smoothstep(1.632, 1.645, y) * (1 - smoothstep(1.672, 1.680, y)) * front
    bag = np.exp(-((np.hypot((x - .0315) / 1.5, y - 1.7120) - .0118) / .0010) ** 2) * (y < 1.706) * front
    return brow * .8 + ray * .5 + fold * .9 + bag


def eyes(skel, density=3.0):
    """Eyeballs, and upper lids that turn on the bones eyelid_l and eyelid_r (45 degrees forward closes them)."""
    parts = []
    form = Sculpt().add(ellipsoid(EYE, (EYE_R,) * 3), 0)
    a, b = np.meshgrid(np.linspace(-88, 88, 15), np.linspace(-78, 78, 13), indexing="ij")
    ra, rb = np.radians(a), np.radians(b)
    d = np.stack([np.sin(ra) * np.cos(rb), np.sin(rb), np.cos(ra) * np.cos(rb)], -1).reshape(-1, 3)
    ball = Part("eye_l", EYE + d * EYE_R, _facing(grid_faces(15, 13), d), "eye", uv=np.stack([a, b], -1).reshape(-1, 2) * EYE_R * .0175, normals=d,
                form=form, bones="eye_l", density=density * 1.8)
    ball.data["island"] = np.zeros(len(d), int)
    a, b = np.meshgrid(np.linspace(-78, 78, 13), np.array([13, 16, 27, 44, 64, 84.0]), indexing="ij")
    # The edge is highest a little inside the middle and runs down to the outer corner.
    b = b - 21.0 * (np.abs(a + 8) / 78) ** 2 * (b < 28) + 3.0 * (a / 78) * (b < 28)
    ra, rb = np.radians(a), np.radians(b)
    d = np.stack([np.sin(ra) * np.cos(rb), np.sin(rb), np.cos(ra) * np.cos(rb)], -1)
    r = np.where(np.arange(6) == 0, EYE_R + .0003, EYE_R + .0013)[None, :, None]
    verts = (EYE + d * r).reshape(-1, 3)
    lid = Part("lid_l", verts, _facing(grid_faces(13, 6), d.reshape(-1, 3)), "skin", uv=np.stack([a, b], -1).reshape(-1, 2) * EYE_R * .0175,
               normals=d.reshape(-1, 3), bones="eyelid_l", density=density)
    lid.data.update(island=np.zeros(len(verts), int), lid=True)
    lid.st = np.tile(np.arange(6.0), 13)[:, None] / 5
    parts += [ball, lid]
    return parts


def flow_field(paths, mirrored=False):
    """Strand coordinates near a set of lock centre-lines, for hair_shader. mirrored: the locks are given for +X only."""
    from scipy.spatial import cKDTree

    points = np.vstack(paths)
    way = np.vstack([quat.normalize(np.gradient(p, axis=0)) for p in paths])
    which = np.concatenate([np.full(len(p), k) for k, p in enumerate(paths)])
    run = np.concatenate([np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]) for p in paths])
    tree = cKDTree(points)
    centre = points.mean(0)

    def coordinates(p):
        q = np.concatenate([np.abs(p[:, :1]), p[:, 1:]], 1) if mirrored else p
        _, i = tree.query(q)
        off = q - points[i]
        side = quat.normalize(quat.cross(way[i], q - centre))
        return which[i] * .317 + np.sum(off * side, 1), run[i] + np.sum(off * way[i], 1)

    return coordinates


def _facing(faces, normals):
    """All triangles counter-clockwise seen from outside a unit sphere."""
    a, b, c = (normals[faces[:, k]] for k in range(3))
    wrong = np.sum(np.cross(b - a, c - a) * a, 1) < 0
    return np.where(wrong[:, None], faces[:, ::-1], faces)


# -- surfaces ---------------------------------------------------------------

def skin_shader(look):
    def skin(s):
        p = s.p
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        big, fine = fbm(p, .05, 3, seed=2), fbm(p, .0022, 2, seed=3)
        s.height += .00006 * fine + .00012 * fbm(p, .006, 2, seed=4)
        base = np.asarray(look.skin)
        color = np.tile(base, (len(p), 1)) * (1 + .10 * big + .03 * fine)[:, None]
        face = (y > 1.58) & (z > 0)
        warm = np.exp(-(((x - .041) / .020) ** 2 + ((y - 1.678) / .018) ** 2)) * face + .7 * np.exp(-((x / .012) ** 2 + ((y - 1.673) / .010) ** 2)) * (z > .07)
        color = mix(color, base * (1.12, .82, .76), .55 * warm)
        c = look.chin * .35
        line = np.exp(-((y - lip_line(look, x)) / .0008) ** 2) * (x < .0242) * (z > .055)
        soft = smoothstep(0, 1, np.clip(1 - np.abs(y - 1.6444 + c - (.0014 + look.smile) * (x / .0245) ** 2) / (.0100 * np.clip(1 - (x / .0250) ** 2, 1e-3, 1) ** .8), 0, 1) * 3) * (z > .055) * (x < .0255)
        color = mix(color, look.lip_colour, .80 * soft)
        color *= (1 - .65 * line)[:, None]
        # Brows: soft hairs along the bone, thick by the nose and fading at the temple.
        arc = 1.7352 + .0052 * np.sin(np.clip((x - .013) / .044, 0, 1) * np.pi * .72)
        wide = np.interp(x, [.011, .016, .030, .044, .057], [.0020, .0034, .0032, .0022, .0006])
        hairs = .80 + .35 * fbm(np.stack([x * 3 + y * 5, y * 1.2 - x * .7, 0 * x], 1), .004, 2, seed=12)
        fade = smoothstep(.010, .017, x) * smoothstep(.060, .046, x) * (z > .02)
        brow = np.exp(-(np.abs(y - arc) / wide) ** 2.4) * fade * hairs
        color = mix(color, np.asarray(look.hair) * (1.1 if not look.age else 1.0), .92 * np.clip(brow, 0, 1))
        # A shadow round the eyes, and lashes on the lid's edge.
        near = np.exp(-(((x - .0310) / .020) ** 2 + ((y - 1.7135) / .0125) ** 2)) * face
        color *= (1 - .38 * near)[:, None]
        if s.data.get("lid"):
            color = mix(color, (.012, .009, .008), smoothstep(.34, .22, s.st[:, 0]))
        if look.tired:
            under = np.exp(-(((x - .0295) / .0135) ** 2 + ((y - 1.7000 - .10 * (x - .030)) / .0042) ** 2)) * face
            color = mix(color, base * (.62, .56, .66), .75 * look.tired * under)
            s.height -= .00035 * look.tired * np.exp(-((y - 1.6975 - .16 * np.abs(x - .028)) / .0010) ** 2) * (np.abs(x - .029) < .012) * face
        if look.hairline:
            # Fine hairs lie over the skin where the hair begins.
            gap = -.66 * (y - look.hairline[0]) + .75 * (z - look.hairline[1])
            wisps = fbm(np.stack([(x + .4 * z) * 8, gap * .8, 0 * x], 1), .010, 3, seed=22)
            color = mix(color, np.asarray(look.hair) * 1.6, np.clip(smoothstep(.011, .0, gap - .007 * wisps), 0, 1) * (y > 1.70) * .85)
        color *= (1 - .55 * s.cavity)[:, None]
        if look.age:
            f = np.clip(furrows(p), 0, 1) * face
            s.height -= .0004 * f
            color *= (1 - .30 * look.age * f)[:, None]
            spots = smoothstep(.45, .7, fbm(p, .012, 2, seed=14)) * look.age
            color = mix(color, base * (.62, .52, .45), .4 * spots)
        s.color = color
        s.rough = np.clip(.62 + .06 * fine - .14 * soft + .06 * big - .08 * warm, .3, .85)
    return skin


def eye_shader(look):
    def eye(s):
        d = quat.normalize(s.p - EYE)
        # The gaze is level, very slightly down.
        angle = np.degrees(np.arccos(np.clip(d @ quat.normalize(np.array([-.02, -.03, 1.0])), -1, 1)))
        white = np.tile((.40, .375, .345), (len(d), 1)) * (1 - .35 * smoothstep(30, 60, angle))[:, None]
        turn = np.arctan2(d[:, 1], d[:, 0])
        fibre = .75 + .35 * np.sin(turn * 37 + 3 * np.sin(turn * 11))
        iris = np.asarray(look.iris) * (fibre * (1.35 - .55 * smoothstep(13, 29, angle)))[:, None]
        color = mix(white, iris, smoothstep(30, 28, angle))
        color = mix(color, (.004, .004, .004), np.maximum(smoothstep(13, 11.5, angle), .75 * np.exp(-((angle - 29) / 1.6) ** 2)))
        # A small light above the pupil keeps the eye alive where no lamp is mirrored in it.
        glint = np.degrees(np.arccos(np.clip(d @ quat.normalize(np.array([-.02, .22, 1.0])), -1, 1)))
        s.color = mix(color, (.62, .62, .60), .85 * smoothstep(4.2, 2.6, glint))
        s.rough[:] = .08
        s.metal[:] = 0
        # The ball turns: shadows of the lids must not turn with it.
        s.ao[:] = .9
    return eye


def hair_shader(colour, shine=.58, grey=0.0):
    """Strands run along the sculpted locks: data['flow'](points) gives, per point, a coordinate across the
    strands and one along them, in metres."""
    def hair(s):
        across, along = s.data["flow"](s.p) if "flow" in s.data else (s.p[:, 0] + .4 * s.p[:, 2], s.p[:, 1])
        strand = fbm(np.stack([across * 9, along * .35, 0 * along], 1), .012, 4, seed=6)
        s.height += .00065 * strand + .00022 * np.sin(across / .0011 * np.pi)
        tone = np.asarray(colour) * (1 + .9 * strand)[:, None]
        if grey:
            tone = mix(tone, (.40, .39, .37), np.clip(grey + .5 * strand, 0, 1))
        s.color = tone * (1 - .55 * s.cavity)[:, None] * (.70 + .30 * s.ao)[:, None]
        s.rough = np.clip(shine + .25 * np.abs(strand), .35, .9)
    return hair


def short_hair(seed=8, count=90, band=None):
    """Short thick hair in overlapping tufts, combed by hand. band: height above which it stands out of a bandage."""
    rng = np.random.default_rng(seed)
    s = Sculpt()
    cap = Sculpt().add(ellipsoid((0, 1.755, -.016), (.0785, .0875, .0970)), 0)
    if band is None:
        cap.keep(half_space((0, 1.7690, .050), (0, -.62, .78)), .010).keep(half_space((0, 1.668, -.050), (0, -1, .42)), .014)
        cap.cut(ellipsoid((.078, 1.700, .014), (.020, .034, .030)), .008, True)
    else:
        cap.keep(half_space((0, 1.772, .058), (0, -.55, .83)), .010).keep(half_space((0, 1.690, -.030), (0, -1, .35)), .012)
    s.merge(cap, 0)
    for k in range(count):
        # Even spread over the crown (a Fibonacci spiral), then a little disorder.
        h, a = 1 - (k + .5) / count * (1.12 if band else 1.80), k * 2.39996 + .2 * rng.normal()
        ring = np.sqrt(max(1 - h * h, 0))
        d = np.array([np.sin(a) * ring, h, np.cos(a) * ring])
        root = np.array([0, 1.755, -.016]) + d * (.0765, .0850, .0945)
        if band is None:
            if -.62 * (root[1] - 1.773) + .78 * (root[2] - .050) > 0 or -(root[1] - 1.676) + .42 * (root[2] + .050) > 0 or (-.036 < root[2] < .010 and root[1] < 1.730) or (root[2] >= .010 and root[1] < 1.708):
                continue
        elif root[2] > .045 and root[1] < 1.795 or root[1] < band:
            continue
        sweep = np.array([.30 * np.sign(d[0] + .15), -.35 - .5 * (1 - h), -.45]) if band is None else np.array([.0, .25, .45])
        way = quat.normalize(d * (.45 if band is None else .75) + sweep + .22 * rng.normal(0, 1, 3))
        long = .034 if band is None else .030
        s.add(tube([root - way * .004, root + way * long * .55 + d * .003, root + way * long - d * .004], [.0120, .0095, .0016], samples=8, flat=(1, .62), up=d), .0045)
    return s
