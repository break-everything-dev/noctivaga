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

UP = (0, 1, 0)
EYE = np.array([.0310, 1.7120, .0585])
EYE_R = .0128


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


def head_sculpt(look):
    s = Sculpt()
    w, c, n, f = look.jaw, look.chin, look.nose, look.lips
    s.add(ellipsoid((0, 1.7440, -.0150), (.0735, .0880, .0920)))                                      # skull
    s.add(ellipsoid((0, 1.7230, .0080), (.0655, .0850, .0735)), .030)                                 # brow to cheeks
    s.add(ellipsoid((0, 1.6600 - c * .4, .0170), (.0565 + w * .6, .0545 + c * .5, .0605)), .036)      # lower face
    s.add(tube([(.0585, 1.6960, -.0130), (.0520 + w * .7, 1.6560, -.0010), (.0365 + w, 1.6270 - c * .7, .0250), (.0160 + w * .6, 1.6150 - c, .0470), (0, 1.6130 - c, .0510)],
               [.0095, .0100 + w * .3, .0100 + w * .3, .0100, .0100], samples=30), .034, True)                          # jaw
    s.add(ellipsoid((.0425, 1.6885, .0425), (.0185, .0150, .0215)), .040, True)                       # cheek bones
    if look.cheek:
        s.cut(ellipsoid((.0530, 1.6560, .0460), (.0150 - look.cheek, .0200, .0180)), .024, True)
    # The brow runs in one clean line into the side of the nose.
    b = look.brow
    s.add(tube([(.0050, 1.7080, .0745), (.0095, 1.7225, .0745), (.0230, 1.7320, .0700 + b), (.0420, 1.7310, .0560 + b), (.0560, 1.7220, .0360)],
               [.0055, .0062, .0070 + b * .4, .0068 + b * .4, .0045], samples=24), .012, True)
    s.add(tube([(0, 1.7260, .0735), (0, 1.7090, .0790 + n * .5), (0, 1.6880, .0880 + n), (0, 1.6740 - n * .3, .0905 + n)], [.0070, .0066, .0074, .0082 + n * .3], samples=18), .012)
    s.add(ellipsoid((.0098 + n * .3, 1.6715 - n * .3, .0772 + n * .5), (.0064, .0060, .0088)), .008, True)   # wings
    s.cut(ellipsoid((.0062, 1.6640 - n * .3, .0805 + n * .6), (.0036, .0026, .0055)), .004, True)
    s.cut(ellipsoid(EYE + (.0005, .0005, .0175), (.0200, .0108, .0125)), .012, True)                  # sockets
    lid = Sculpt().add(ellipsoid(EYE, (EYE_R + .0013,) * 3), 0)
    lower = Sculpt().merge(lid, 0).keep(half_space(EYE + (0, -.0046, 0), (0, 1, .10)))
    upper = Sculpt().merge(lid, 0).keep(half_space(EYE + (0, .0086, 0), (0, -1, 0)))
    for piece in (lower, upper):
        s.add((piece.__call__, EYE - EYE_R - .004, EYE + EYE_R + .004), .0055, True)
    # Mouth: two soft forms parted by a line.
    m = 1.6450 - c * .35
    s.add(ellipsoid((0, m, .0570), (.0290, .0190, .0205)), .022)
    s.add(tube([(0, m + .0042, .0762), (.0065, m + .0058, .0756), (.0225, m + .0008, .0640)], [.0040 * f, .0047 * f, .0014], samples=14), .0060, True)
    s.add(tube([(0, m - .0052, .0748), (.0110, m - .0045, .0722), (.0215, m - .0002, .0638)], [.0058 * f, .0052 * f, .0014], samples=14), .0060, True)
    s.cut(tube([(0, m + .0002, .0812), (.0120, m + .0007, .0778), (.0245, m + .0012, .0662)], [.0011, .0010, .0002], samples=14), .0022, True)
    s.cut(ellipsoid((0, m + .0135, .0800), (.0020, .0045, .0024)), .006)                              # philtrum
    s.cut(ellipsoid((0, m - .0165, .0715), (.0140, .0026, .0050)), .014)
    s.add(ellipsoid((0, 1.6130 - c, .0510), (.0150 + w * .5, .0120, .0125)), .022)                    # chin
    ear(s)
    s.add(capsule((0, 1.4550, -.0480), (0, 1.6600, -.0200), look.neck, look.neck - .001), .030)
    s.add(capsule((0, 1.4350, -.0500), (0, 1.5000, -.0420), look.neck + .030, look.neck), .030)
    s.add(tube([(.0480, 1.6560, -.0300), (.0290, 1.5600, .0000), (.0100, 1.4820, .0060)], [.0070, .0085, .0060], samples=12), .018, True)     # neck cords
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
    fold = np.exp(-((x - (.0155 + (1.6760 - y) * .42) - wob) / .0017) ** 2) * smoothstep(1.632, 1.645, y) * (1 - smoothstep(1.672, 1.680, y)) * front
    bag = np.exp(-((np.hypot((x - .0315) / 1.5, y - 1.7120) - .0118) / .0010) ** 2) * (y < 1.706) * front
    return brow * .8 + ray * .5 + fold * 1.6 + bag


def eyes(skel, density=3.0):
    """Eyeballs, and upper lids that turn on the bones eyelid_l and eyelid_r (45 degrees forward closes them)."""
    parts = []
    form = Sculpt().add(ellipsoid(EYE, (EYE_R,) * 3), 0)
    a, b = np.meshgrid(np.linspace(-72, 72, 13), np.linspace(-62, 62, 11), indexing="ij")
    ra, rb = np.radians(a), np.radians(b)
    d = np.stack([np.sin(ra) * np.cos(rb), np.sin(rb), np.cos(ra) * np.cos(rb)], -1).reshape(-1, 3)
    ball = Part("eye_l", EYE + d * EYE_R, _facing(grid_faces(13, 11), d), "eye", uv=np.stack([a, b], -1).reshape(-1, 2) * EYE_R * .0175, normals=d,
                form=form, bones="head", density=density)
    ball.data["island"] = np.zeros(len(d), int)
    a, b = np.meshgrid(np.linspace(-78, 78, 13), np.array([10, 13, 24, 40, 60, 84.0]), indexing="ij")
    b = b - 5.0 * (np.abs(a) / 78) ** 2 * (b < 20) + 3.0 * (a / 78) * (b < 20)
    ra, rb = np.radians(a), np.radians(b)
    d = np.stack([np.sin(ra) * np.cos(rb), np.sin(rb), np.cos(ra) * np.cos(rb)], -1)
    r = np.where(np.arange(6) == 0, EYE_R + .0003, EYE_R + .0013)[None, :, None]
    verts = (EYE + d * r).reshape(-1, 3)
    lid = Part("lid_l", verts, _facing(grid_faces(13, 6), d.reshape(-1, 3)), "skin", uv=np.stack([a, b], -1).reshape(-1, 2) * EYE_R * .0175,
               normals=d.reshape(-1, 3), bones="eyelid_l", density=density)
    lid.data.update(island=np.zeros(len(verts), int), lid=True)
    parts += [ball, lid]
    return parts


def _facing(faces, normals):
    """All triangles counter-clockwise seen from outside a unit sphere."""
    a, b, c = (normals[faces[:, k]] for k in range(3))
    wrong = np.sum(np.cross(b - a, c - a) * a, 1) < 0
    return np.where(wrong[:, None], faces[:, ::-1], faces)


def add_eyelids(skel):
    for side, k in (("l", 1), ("r", -1)):
        skel.add(f"eyelid_{side}", "head", EYE * (k, 1, 1), (0, 1, 0), (0, 0, 1))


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
        line = np.exp(-((y - (1.6452 - c + .0009 * (x / .0245) ** 2)) / .0008) ** 2) * (x < .0245) * (z > .055)
        soft = smoothstep(0, 1, np.clip(1 - np.abs(y - 1.6448 + c) / (.0088 * np.sqrt(np.clip(1 - (x / .0255) ** 2, 1e-4, 1))), 0, 1) * 3) * (z > .055) * (x < .0255)
        color = mix(color, look.lip_colour, .80 * soft)
        color *= (1 - .65 * line)[:, None]
        # Brows: a thin dark arc that follows the bone.
        arc = 1.7365 + .0042 * np.sin(np.clip((x - .012) / .040, 0, 1) * np.pi * .75) - .02 * np.clip(x - .045, 0, 1)
        wide = np.interp(x, [.010, .018, .040, .056], [.0020, .0032, .0026, .0004])
        hairs = .75 + .25 * np.sin(x * 5200 + y * 2600)
        brow = smoothstep(1.0, .35, np.abs(y - arc) / wide) * (x > .010) * (x < .056) * (z > .03) * hairs
        color = mix(color, np.asarray(look.hair) * (1.6 if not look.age else 1.0), .85 * brow)
        # A shadow round the eyes, and lashes on the lid's edge.
        near = np.exp(-(((x - .0310) / .020) ** 2 + ((y - 1.7135) / .0125) ** 2)) * face
        color *= (1 - .38 * near)[:, None]
        if s.data.get("lid"):
            edge = np.degrees(np.arcsin(np.clip((p[:, 1] - EYE[1]) / (EYE_R + .001), -1, 1)))
            color = mix(color, (.012, .009, .008), smoothstep(15, 10.5, edge))
        color *= (1 - .55 * s.cavity)[:, None]
        if look.age:
            f = np.clip(furrows(p), 0, 1) * face
            s.height -= .0004 * f
            color *= (1 - .30 * look.age * f)[:, None]
            spots = smoothstep(.45, .7, fbm(p, .012, 2, seed=14)) * look.age
            color = mix(color, base * (.62, .52, .45), .4 * spots)
        s.color = color
        s.rough = np.clip(.52 + .05 * fine - .12 * soft + .06 * big, .3, .8)
    return skin


def eye_shader(look):
    def eye(s):
        d = quat.normalize(s.p - EYE)
        # The gaze is level, very slightly down.
        angle = np.degrees(np.arccos(np.clip(d @ quat.normalize(np.array([-.02, -.03, 1.0])), -1, 1)))
        white = np.tile((.40, .375, .345), (len(d), 1)) * (1 - .35 * smoothstep(30, 60, angle))[:, None]
        turn = np.arctan2(d[:, 1], d[:, 0])
        fibre = .75 + .35 * np.sin(turn * 37 + 3 * np.sin(turn * 11))
        iris = np.asarray(look.iris) * (fibre * (1.35 - .55 * smoothstep(12, 26, angle)))[:, None]
        color = mix(white, iris, smoothstep(27, 25, angle))
        color = mix(color, (.004, .004, .004), np.maximum(smoothstep(12, 10.5, angle), .75 * np.exp(-((angle - 26) / 1.5) ** 2)))
        s.color = color
        s.rough[:] = .08
        s.metal[:] = 0
    return eye


def hair_shader(colour, shine=.34, grey=0.0):
    """Strands follow the sculpted locks: st, if given, holds the direction of flow."""
    def hair(s):
        p = s.p
        flow = s.data["flow"](p) if "flow" in s.data else np.tile((0, -1.0, 0), (len(p), 1))
        side = quat.normalize(quat.cross(s.n, flow))
        across = np.sum(p * side, 1)
        along = np.sum(p * flow, 1)
        strand = fbm(np.stack([across * 14, along * .9, across * 0], 1), .012, 3, seed=6)
        s.height += .00055 * strand + .0004 * np.sin(across / .0011 * np.pi)
        tone = np.asarray(colour) * (1 + .9 * strand)[:, None]
        if grey:
            tone = mix(tone, (.40, .39, .37), np.clip(grey + .5 * strand, 0, 1))
        s.color = tone * (1 - .75 * s.cavity)[:, None] * (.55 + .45 * s.ao)[:, None]
        s.rough = np.clip(shine + .22 * np.abs(strand), .25, .8)
    return hair
