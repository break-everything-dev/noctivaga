"""The Night-Hound: great as a horse, gaunt, high in the withers, its long head carried low.

Built on the Mesh2Motion fox. Bones keep the fox's directions and take new
lengths, so that its clips still fit.
"""

from __future__ import annotations

from pathlib import Path

import numpy as np

from lib import quat
from lib.model import Model, auto_weights, spikes
from lib.noise import cells, fbm, ridged, smoothstep
from lib.paint import mix
from lib.sdf import Sculpt, capsule, ellipsoid, loft, tube
from lib.skeleton import Skeleton

from .human import ramp, sculpt_part

UP = (0, 1, 0)
# How much longer than the fox's each bone is made.
LENGTHS = {
    "back_leg_upper": 1.10, "back_leg_lower": 1.14, "back_leg_ankle": 1.16, "back_leg_foot": 1.12, "back_leg_toe": 1.2, "back_leg_tip": 1.8,
    "front_leg_shoulder": 1.15, "front_leg_upper": 1.18, "front_leg_lower": 1.30, "front_leg_ankle": 1.34, "front_leg_foot": 1.2, "front_leg_tip": 1.7,
    "spine_1": 1.05, "spine_2": 1.10, "spine_3": 1.10, "spine_4": 1.12, "spine_5": 1.05, "head": 1.25, "nose": 1.30, "head_tip": 2.1,
    "mouth": 1.0, "mouth_tip": 3.4, "ear_1": .55, "ear_2": .9, "ear_tip": .8,
    "tail_1": 1.0, "tail_2": .75, "tail_3": .72, "tail_4": .72, "tail_tip": .8,
}


def skeleton(m2m):
    skel = Skeleton.from_glb(Path(m2m) / "fox/model.glb")
    for i, name in enumerate(skel.names):
        base = name[:-2] if name.endswith(("_l", "_r")) else name
        skel.rest_t[i] *= LENGTHS.get(base, 1.0)
    # Legs of different length: lift the hips onto the hind legs, then arch the back up to the shoulders.
    lift = 1.0
    skel.rest_t[skel.index["hips"]] *= 1.0
    for _ in range(12):
        _, pos = skel.rest_global()
        lift = pos[skel.index["back_leg_toe_l"]][1] - .035
        skel.rest_t[skel.index["hips"]][2] -= lift                                 # the root lies on its back: its Z is up
        _, pos = skel.rest_global()
        rise = pos[skel.index["front_leg_foot_l"]][1] - .045
        rot = skel.rest_global()[0]
        for bone in ("spine_1", "spine_2", "spine_3"):
            i = skel.index[bone]
            skel.rest_t[i] += quat.rotate(quat.inv(rot[skel.parents[i]]), np.array([0, -rise / 3, 0]))
    return skel


def places(skel):
    _, pos = skel.rest_global()
    return {n: pos[i] for i, n in enumerate(skel.names)}


RADII = {
    "hips": .15, "spine_1": .13, "spine_2": .17, "spine_3": .20, "spine_4": .13, "spine_5": .11, "head": .10, "nose": .07, "chest": .16, "stomach": .10,
    "tail_1": .05, "tail_2": .035, "tail_3": .03, "tail_4": .025,
    **{f"{b}_{s}": r for s in "lr" for b, r in (("back_leg_pelvis", .11), ("back_leg_upper", .10), ("back_leg_lower", .06), ("back_leg_ankle", .04), ("back_leg_foot", .045),
                                                ("back_leg_toe", .045), ("front_leg_shoulder", .12), ("front_leg_upper", .075), ("front_leg_lower", .045),
                                                ("front_leg_ankle", .045), ("front_leg_foot", .05))},
}


def body_sculpt(P):
    s = Sculpt()
    lambda x, y, z: np.array([x, y, z], float)
    hips, s1, s2, s3, s4, s5, head = (P[n] for n in ("hips", "spine_1", "spine_2", "spine_3", "spine_4", "spine_5", "head"))
    # Trunk: starved loin, a keel of a chest.
    s.add(loft([hips + (0, .00, -.10), hips + (0, .03, .10), s1 + (0, .02, .0), s2 + (0, -.01, 0), (s2 + s3) / 2 + (0, -.02, 0), s3 + (0, -.01, .02), s4 + (0, -.02, -.04)],
               [.070, .128, .098, .140, .172, .165, .105], [.07, .125, .100, .130, .165, .170, .125], [.08, .130, .095, .190, .290, .300, .170], up=UP, power=2.1, samples=30), 0)
    s.add(ellipsoid(s3 + (0, .145, -.13), (.075, .125, .235), quat.euler(x=8)), .09)                                  # withers
    s.add(ellipsoid(s3 + (.110, .085, -.055), (.030, .185, .095), quat.euler(x=22, z=14)), .035, True)               # shoulder blades
    # Neck: long, roped with sinew, hung forward and down.
    s.add(loft([s3 + (0, .02, .06), s4, s5, head + (0, .0, -.02)], [.135, .108, .088, .080], [.150, .112, .092, .080], [.225, .170, .118, .086], up=UP, samples=18), .07)
    s.add(tube([s3 + (.085, .07, .04), s4 + (.092, .055, .0), s5 + (.076, .03, 0), head + (.068, .0, -.02)], [.032, .027, .021, .016]), .022, True)
    s.add(tube([s3 + (.05, -.24, .06), s4 + (.050, -.145, .02), s5 + (.034, -.100, .02), head + (.030, -.07, .0)], [.026, .022, .018, .013]), .02, True)
    skull(s, P)
    # Hind legs.
    hip, knee, hock, foot, toe = (P[f"back_leg_{n}_l"] for n in ("upper", "lower", "ankle", "foot", "toe"))
    s.add(ellipsoid(hips + (.080, .055, -.02), (.055, .085, .130), quat.euler(x=-20)), .05, True)                     # hip bone
    s.add(loft([hip + (-.03, .13, .03), hip + (-.01, .02, .02), (hip + knee) / 2 + (0, 0, .02), knee], [.066, .088, .072, .044], [.11, .135, .092, .050], [.11, .140, .100, .050],
               up=(0, 0, 1), samples=15), .05, True)
    s.add(loft([knee + (0, .01, 0), (knee * 2 + hock) / 3, (knee + hock * 2) / 3, hock], [.045, .042, .028, .030], [.048, .042, .030, .032], [.052, .058, .036, .040], up=(0, 0, 1), samples=12), .025, True)
    s.add(tube([knee * .4 + hock * .6 + (0, -.01, -.050), hock + (0, .015, -.045)], [.010, .013]), .014, True)        # Achilles
    s.add(loft([hock, (hock + foot) / 2, foot], [.032, .026, .032], [.033, .027, .032], up=(0, 0, 1), samples=9), .015, True)
    paw(s, foot, toe, P["back_leg_tip_l"], 1.05)
    # Forelegs.
    a, b, c, d, e = (P[f"front_leg_{n}_l"] for n in ("shoulder", "upper", "lower", "ankle", "foot"))
    s.add(loft([a + (.0, .02, -.02), (a + b) / 2 + (.01, 0, .0), b], [.076, .080, .058], [.11, .122, .074], [.11, .106, .074], up=(0, 0, 1), samples=12), .06, True)
    s.add(loft([b, (b * 2 + c) / 3, (b + c * 2) / 3, c], [.056, .052, .035, .039], [.060, .049, .034, .039], [.072, .066, .040, .041], up=(0, 0, 1), samples=12), .035, True)
    s.add(tube([b + (0, .03, -.055), c + (0, .05, -.030)], [.018, .008]), .015, True)
    s.add(loft([c, (c * 2 + d) / 3, (c + d * 2) / 3, d], [.040, .029, .027, .036], [.039, .028, .027, .035], up=(0, 0, 1), samples=12), .018, True)
    paw(s, d, e, P["front_leg_tip_l"], 1.25)
    # Tail: a bare whip.
    s.add(tube([hips + (0, .02, -.12), P["tail_1"], P["tail_2"], P["tail_3"], P["tail_4"], P["tail_tip"]], [.050, .040, .027, .020, .014, .006], samples=30), .05)

    middle = lambda z: np.interp(z, [hips[2] - .2, hips[2], s1[2], s2[2], s3[2], s4[2]], [hips[1], hips[1], s1[1], s2[1], s3[1], s4[1]])

    def detail(p):
        x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
        rel = y - middle(z)
        # Ribs lean back from the breast bone to the spine.
        cage = ramp(z, s1[2] + .02, s1[2] + .14) * (1 - ramp(z, s3[2] + .02, s3[2] + .16)) * ramp(rel, -.30, -.16) * (1 - ramp(rel, .03, .12)) * ramp(x, .03, .07)
        wave = np.sin((z + .42 * rel + .5 * x) / .066 * 2 * np.pi)
        out = .0125 * cage * (np.abs(wave * .5 + .5) ** .8 - .5)
        # Spine: a row of knuckles from skull to tail.
        ridge = (1 - ramp(x, .012, .034)) * ramp(rel, .02, .06)
        out += .013 * ridge * np.abs(np.sin(z / .074 * np.pi)) ** .7
        out += .004 * fbm(p, .09, 3, seed=2) - .0045 * smoothstep(.62, .9, ridged(p * (1, .5, 1.4), .06, 2, seed=6)) * (1 - cage)
        return out

    return s.displace(detail)


def paw(s, ankle, ball, tip, size):
    """Long, spread, almost fingers."""
    s.add(ellipsoid(ball + (0, .012, -.005), (.050 * size, .030 * size, .055 * size)), .025, True)
    s.add(capsule(ankle, ball + (0, .015, -.01), .028 * size, .030 * size), .02, True)
    ahead = np.array([0, 0, 1.0])
    for k, (side, reach) in enumerate(((-.62, .098), (-.20, .125), (.20, .125), (.62, .098))):
        root = ball + (side * .060 * size, .010, .028)
        d = quat.normalize(ahead + (side * .52, 0, 0))
        knuckle = root + d * reach * .42 * size + (0, .022 * size, 0)
        s.add(capsule(root, knuckle, .0165 * size, .0150 * size), .012, True)
        s.add(capsule(knuckle, root + d * reach * size + (0, -.014, 0), .0150 * size, .0125 * size), .006, True)


def claws(P):
    bases, tips, r, bend = [], [], [], []
    for ball, size in ((P["back_leg_toe_l"], 1.05), (P["front_leg_foot_l"], 1.25)):
        for side, reach in ((-.62, .098), (-.20, .125), (.20, .125), (.62, .098)):
            root = ball + (side * .060 * size, .010, .028)
            d = quat.normalize(np.array([side * .52, 0, 1.0]))
            a = root + d * (reach + .002) * size + (0, -.008, 0)
            for flip in (1, -1):
                f = np.array([flip, 1, 1])
                bases.append(a * f)
                tips.append((a + d * .052 * size + (0, -.030, 0)) * f)
                r.append(.0095 * size)
                bend.append((0, .010, 0))
    return bases, tips, r, bend


def skull(s, P):
    head, _nose, tip = P["head"], P["nose"], P["head_tip"]
    way = quat.normalize(tip - head)
    length = np.linalg.norm(tip - head)
    up = quat.normalize(np.array([0, 1.0, 0]) - way * way[1])
    at = lambda k, h=0.0, x=0.0: head + way * length * k + up * h + np.array([x, 0, 0])
    s.add(loft([at(-.06), at(.10, .012), at(.26, .010), at(.42, .0), at(.66, -.008), at(.88, -.010), at(1.0, -.016)],
               [.074, .096, .086, .058, .046, .042, .028], [.066, .082, .066, .042, .034, .034, .020], [.066, .058, .040, .026, .020, .020, .012], up=up, power=2.2, samples=24), .03)
    s.add(tube([at(.02, .055, .070), at(.18, .036, .094), at(.33, .008, .080), at(.46, -.006, .058)], [.015, .021, .017, .010]), .016, True)   # cheek bones
    s.add(tube([at(.04, .082, .020), at(.24, .078, .038), at(.38, .044, .042)], [.012, .018, .010]), .016, True)                              # brow
    s.cut(ellipsoid(at(.255, .038, .076), (.025, .022, .036)), .012, True)                                                                  # sockets
    s.cut(ellipsoid(at(.985, .004, .013), (.006, .007, .020)), .005, True)                                                                  # nostrils
    s.add(ellipsoid(at(.97, .002), (.028, .020, .032)), .012)
    # Ears: long ragged blades, laid back.
    for flip in (1, -1):
        root = at(.03, .070, flip * .058)
        s.add(tube([root, root + (flip * .045, .100, -.045), root + (flip * .085, .185, -.130), root + (flip * .100, .235, -.235)], [.034, .050, .038, .006],
                   flat=(.95, .40), up=(flip * .7, -.35, .6), samples=16), .022)


def jaw_sculpt(P):
    s = Sculpt()
    hinge, tip = P["mouth"], P["mouth_tip"]
    back = P["head"] * .55 + hinge * .45
    side = lambda p, x: np.asarray(p, float) + (x, 0, 0)
    way = tip - hinge
    s.add(tube([side(back, .068) + (0, -.012, 0), side(hinge, .063) + (0, -.006, 0), side(hinge + way * .5, .043), side(hinge + way * .9, .025)],
               [.027, .027, .020, .016], flat=(.62, 1.2), up=(1, 0, 0), samples=20), 0, True)
    s.add(capsule(hinge + way * .86, tip + (0, -.002, 0), .018, .015), .022)
    s.add(loft([hinge + (0, -.010, 0), hinge + way * .5 + (0, -.010, 0), hinge + way * .92 + (0, -.006, 0)], [.050, .036, .018], [.009, .008, .007], up=UP), .012)
    return s


def teeth(P):
    """Too many, in crooked double rows, longest in front."""
    rng = np.random.default_rng(12)
    head, tip = P["head"], P["head_tip"]
    way = quat.normalize(tip - head)
    length = np.linalg.norm(tip - head)
    up = quat.normalize(np.array([0, 1.0, 0]) - way * way[1])
    upper = [[], [], [], []]
    for row, (count, inset, long) in enumerate(((17, 0.0, 1.0), (11, .010, .7))):
        for k in np.linspace(.36, .985, count):
            wide = np.interp(k, [.36, .66, .88, 1.0], [.059, .043, .039, .020]) - inset
            for flip in (1, -1):
                j = rng.normal(0, 1, 4)
                a = head + way * length * (k + .008 * j[0]) - up * (np.interp(k, [.36, 1], [.018, .020])) + (flip * wide, 0, 0)
                size = (.030 + .030 * np.exp(-((k - .90) / .06) ** 2)) * long * (1 + .22 * j[1])
                upper[0].append(a + up * .008)
                upper[1].append(a - up * size + way * (.008 * j[2] - .004) + (flip * (.006 + .004 * j[3]), 0, 0))
                upper[2].append(.0056 * (.8 + .2 * long) * (1 + size * 4))
                upper[3].append(-way * .004)
    lower = [[], [], [], []]
    hinge, end = P["mouth"], P["mouth_tip"]
    jaw = end - hinge
    for count, inset, long in ((16, 0.0, 1.0), (9, .009, .7)):
        for k in np.linspace(.20, 1.0, count):
            wide = np.interp(k, [.2, .5, .9, 1.02], [.055, .043, .025, .010]) - inset
            for flip in (1, -1):
                j = rng.normal(0, 1, 4)
                a = hinge + jaw * k + (flip * wide, .010, 0)
                size = (.026 + .034 * np.exp(-((k - .93) / .07) ** 2)) * long * (1 + .22 * j[1])
                lower[0].append(a)
                lower[1].append(a + (flip * .005 * (1 + j[3]), size + .006, .004 * j[2]))
                lower[2].append(.0054 * (1 + size * 4))
                lower[3].append((0, 0, .003))
    return upper, lower


def quills(P):
    """A starved mane: long stiff bristles standing off the withers and thinning down the back."""
    rng = np.random.default_rng(5)
    line = [("spine_5", .075), ("spine_4", .115), ("spine_3", .235), ("spine_2", .175), ("spine_1", .105), ("hips", .135)]
    z = np.array([P[n][2] for n, _ in line])[::-1]
    y = np.array([P[n][1] + h for n, h in line])[::-1]
    out = [[], [], [], []]
    for at in np.concatenate([np.linspace(z[5] - .02, z[2] - .12, 30), np.linspace(z[2] - .16, z[0], 12)]):
        j = rng.normal(0, 1, 5)
        mass = np.exp(-((at - P["spine_3"][2] + .10) / .24) ** 2)
        size = .07 + .17 * mass * (1 + .25 * j[0])
        a = np.array([.016 * j[1], np.interp(at, z, y) - .035, at + .010 * j[2]])
        out[0].append(a)
        out[1].append(a + (.045 * j[3], size, -size * (.75 + .18 * j[4])))
        out[2].append(.0045 + .003 * mass)
        out[3].append((0, size * .12, 0))
    return out


def build(skel):
    model = Model("night_hound", skel)
    P = places(skel)
    lo = np.array([-.42, -.01, P["tail_tip"][2] - .05])
    hi = np.array([.42, P["spine_3"][1] + .36, P["head_tip"][2] + .06])
    model.add(sculpt_part("body", body_sculpt(P), skel, "hide", 8300, .010, weight_radii=RADII, bounds=(lo, hi), smooth=5))
    jaw = jaw_sculpt(P)
    model.add(sculpt_part("jaw", jaw, skel, "hide", 900, .0055, bones="mouth", density=1.4))
    upper, lower = teeth(P)
    model.add(spikes("teeth_upper", *upper[:3], "bone", upper[3], sides=4, rows=2, bones="nose", density=1.5))
    model.add(spikes("teeth_lower", *lower[:3], "bone", lower[3], sides=4, rows=2, bones="mouth", density=1.5))
    mane = spikes("mane", *(lambda q: q[:3])(quills(P)), "bristle", quills(P)[3], sides=3, rows=3)
    mane.weights = auto_weights(np.repeat(np.array(quills(P)[0]), 16, 0), mane.faces, skel, {k: v for k, v in RADII.items() if k.startswith(("spine", "hips"))}, smooth=0)
    model.add(mane)
    nails = claws(P)
    part = spikes("claws", *nails[:3], "claw", nails[3], sides=5, rows=3)
    part.weights = auto_weights(np.repeat(np.array(nails[0]), 24, 0), part.faces, skel, {k: v for k, v in RADII.items() if "toe" in k or "leg_foot" in k}, smooth=0)
    model.add(part)
    model.add(eyes(P))
    return model


def eyes(P):
    head, tip = P["head"], P["head_tip"]
    way, length = quat.normalize(tip - head), np.linalg.norm(tip - head)
    up = quat.normalize(np.array([0, 1.0, 0]) - way * way[1])
    s = Sculpt()
    s.add(ellipsoid(head + way * length * .262 + up * .035 + (.066, 0, 0), (.0140, .0140, .0155)), 0, True)
    v, f = s.mesh(.0035)
    from .human import reduce
    from lib.model import Part

    v, f = reduce(v, f, 160)
    return Part("eyes", v, f, "eye", form=s, bones="head", density=2.0)


# -- surfaces ---------------------------------------------------------------

def hide(s):
    """Bald grey skin, folded and scarred, mangy along the back, stained about the mouth."""
    p = s.p
    big, mid, fine = fbm(p, .22, 4, seed=1), fbm(p, .045, 3, seed=2), fbm(p, .007, 2, seed=3)
    folds = smoothstep(.70, .95, ridged(p * (1.0, .55, 1.5), .030, 3, seed=7))
    d1, d2, _ = cells(p, .0085, 4)
    pores = 1 - smoothstep(.02, .30, d2 - d1)
    s.height += -.0013 * folds - .00045 * pores + .0010 * mid + .0002 * fine
    top = smoothstep(.1, .8, s.n[:, 1])
    color = np.tile((.120, .108, .102), (len(p), 1)) * (1 + .30 * big + .20 * mid)[:, None]
    color = mix(color, (.190, .150, .135), .45 * smoothstep(.0, -.7, s.n[:, 1]))                        # paler, rawer below
    color = mix(color, (.040, .038, .040), np.clip(.55 * top + .30 * smoothstep(.1, .6, big), 0, .8))    # soot on the back
    color = mix(color, (.27, .225, .205), .45 * np.clip(s.edge * (1 + mid), 0, 1))                     # bone close under the skin
    color *= (1 - .55 * folds * .6 - .55 * s.cavity)[:, None]
    # Old scars: pale raked lines in threes.
    rake = np.abs((((p[:, 2] + .35 * p[:, 1] + .02 * big) / .19) % 1) - .5)
    lines = np.minimum(np.abs(rake - .10), np.minimum(np.abs(rake - .16), np.abs(rake - .22)))
    scars = (1 - smoothstep(.004, .012, lines)) * smoothstep(.25, .55, fbm(p, .16, 2, seed=21))
    s.height += .0009 * scars
    color = mix(color, (.30, .235, .215), .6 * scars)
    # What hair is left lies backwards in patches.
    patch = smoothstep(.10, .45, fbm(p, .11, 3, seed=31) + .35 * top - .15)
    hair = fbm(np.stack([p[:, 0] * 9, p[:, 1] * 6, p[:, 2] * 1.0], 1), .012, 2, seed=33)
    s.height += .0010 * patch * hair
    color = mix(color, np.array((.030, .027, .026)) * (1 + .5 * hair)[:, None], .75 * patch * (.6 + .4 * hair))
    s.color = color
    s.rough = np.clip(.62 + .15 * mid + .2 * patch - .15 * s.edge, .3, .95)
    if s.name == "jaw":
        s.color *= .75
        s.rough -= .2


def bone(s):
    t = s.st[:, 0]
    grain = fbm(s.p * (1, 6, 1), .006, 2, seed=8)
    s.color = mix(np.tile((.36, .29, .19), (len(t), 1)), (.12, .075, .045), smoothstep(.45, .0, t)) * (1 + .3 * grain)[:, None]
    s.rough[:] = .38


def claw(s):
    s.color = np.tile((.045, .040, .038), (len(s.p), 1)) * (1 + .8 * s.st[:, :1])
    s.rough[:] = .35


def bristle(s):
    s.color = np.tile((.028, .026, .027), (len(s.p), 1)) * (1 + 2.0 * s.st[:, :1] ** 2)
    s.rough[:] = .55


def eye(s):
    """Pale, lidless, a little light of their own."""
    s.color = np.tile((.55, .58, .52), (len(s.p), 1))
    s.rough[:] = .12
    s.glow[:] = np.clip(.85 + .15 * fbm(s.p, .004, 2), 0, 1)[:, None]


SHADERS = {"hide": hide, "bone": bone, "claw": claw, "bristle": bristle, "eye": eye}
MATERIALS = {"main": dict(emissive=(.78, .92, .80), strength=1.6)}
PACK = "CONVEX"          # hundreds of small cones pack slowly otherwise
TEXTURES = dict(size=2048, reach=.45, edge=.012, cavity=.035, sizes={"emission": 512})


def motion(model, m2m):
    from . import night_hound_motion

    return night_hound_motion.make(model, m2m)
