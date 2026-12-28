"""The Humpt Man: a human bull. Neck and shoulders heaped above a small low head, arms to the knee."""

from __future__ import annotations

import numpy as np

from lib import human_rig, quat
from lib.model import Model, Part, auto_weights, spikes
from lib.noise import cells, fbm, ridged, smoothstep
from lib.paint import mix
from lib.sdf import Sculpt, capsule, ellipsoid, loft, tube

from . import human
from .human import reduce, sculpt_part

UP = (0, 1, 0)
LENGTHS = {"calf": .86, "foot": .84, "ball": 1.10, "clavicle": 1.15, "upperarm": 1.30, "lowerarm": 1.16, "wrist": 1.30, "spine_01": 1.05, "spine_02": 1.05,
           "neck_01": .82, "head": .62, "thigh": (1.25, 1.0, 1.0), "hand": 1.3,
           **{f"{f}_0{k}": 1.28 for f in ("index", "middle", "ring", "pinky", "thumb") for k in (1, 2, 3)}}
RADII = human.radii(True, {"spine_top": .24, "spine_02": .19, "spine_01": .17, "pelvis": .18, "neck_01": .12, "head": .11,
                           **{f"{b}_{s}": r for s in "lr" for b, r in (("clavicle", .13), ("upperarm", .10), ("lowerarm", .085), ("wrist", .06), ("thigh", .12), ("calf", .08), ("foot", .06), ("ball", .055))},
                           **{f"{f}_0{k}_{s}": .02 for s in "lr" for f in ("index", "middle", "ring", "pinky", "thumb") for k in (1, 2, 3)}})


def skeleton(m2m):
    skel = human_rig.reshaped(m2m, LENGTHS)
    # The head is hung out in front of the hump, not set on top of the shoulders.
    rot, pos = skel.rest_global()
    for bone, parent, offset in (("neck_01", "spine_top", (0, .165, .055)), ("head", "neck_01", (0, .085, .125))):
        skel.rest_t[skel.index[bone]] = quat.rotate(quat.inv(rot[skel.index[parent]]), np.array(offset))
    return skel


def places(skel):
    _, pos = skel.rest_global()
    return {n: pos[i] for i, n in enumerate(skel.names)}


def body_sculpt(P, skel):
    s = Sculpt()
    pel, s1, s2, st, neck, head = (P[n] for n in ("pelvis", "spine_01", "spine_02", "spine_top", "neck_01", "head"))
    s.add(loft([pel + (0, -.09, .03), pel + (0, .03, .04), s1 + (0, .03, .03), s2 + (0, .03, .02), st + (0, .06, .0), st + (0, .19, -.02)],
               [.155, .190, .215, .245, .285, .215], [.10, .140, .180, .180, .175, .12], [.12, .135, .140, .155, .190, .16], up=(0, 0, 1), power=2.2, samples=24), 0)
    # The hump: neck and shoulders in one mass, higher than the skull.
    s.add(ellipsoid(st + (0, .255, -.130), (.240, .200, .190), quat.euler(x=-14)), .10)
    s.add(ellipsoid(st + (.135, .205, -.070), (.150, .115, .135), quat.euler(z=-18)), .08, True)
    s.add(ellipsoid(st + (.115, .060, .110), (.130, .105, .075), quat.euler(z=8)), .045, True)                                           # breast
    s.add(ellipsoid(st + (.155, .02, -.150), (.110, .150, .060), quat.euler(z=-14)), .05, True)                                          # back muscle
    s.add(loft([neck + (0, -.03, -.09), neck + (0, .02, .02), head + (0, .03, .02)], [.190, .150, .098], [.13, .115, .080], [.20, .150, .090], up=(0, .8, 1), samples=8), .08)
    skull(s, head)
    sh, el, wr = P["upperarm_l"], P["lowerarm_l"], P["wrist_l"]
    s.add(ellipsoid(sh + (.015, .010, 0), (.115, .118, .118)), .06, True)
    s.add(loft([sh + (-.03, 0, 0), sh + (.10, .0, .0), (sh + el) / 2 + (.03, 0, 0), el], [.100, .094, .082, .062], [.105, .098, .078, .058], [.095, .090, .082, .062], up=UP, samples=15), .05, True)
    s.add(loft([el + (-.02, 0, 0), el + (.09, .004, 0), (el + wr) / 2 + (.04, 0, 0), wr], [.062, .092, .074, .046], [.062, .080, .062, .038], [.062, .076, .060, .036], up=UP, samples=15), .035, True)
    hip, kn, an, ba = P["thigh_l"], P["calf_l"], P["foot_l"], P["ball_l"]
    s.add(ellipsoid(pel + (.090, -.03, -.035), (.105, .125, .100)), .07, True)
    s.add(loft([hip + (0, .04, 0), hip + (.018, -.12, .012), (hip + kn) / 2 + (.018, -.04, .012), kn], [.115, .118, .096, .070], [.115, .115, .095, .070], [.125, .120, .092, .064], up=(0, 0, 1), samples=15), .06, True)
    s.add(loft([kn + (0, .02, 0), kn + (.006, -.10, -.012), (kn + an) / 2 + (0, -.05, -.01), an + (0, .01, 0)], [.068, .072, .054, .046], [.066, .058, .046, .044], [.062, .088, .056, .046], up=(0, 0, 1), samples=15), .03, True)
    s.add(ellipsoid(an + (0, -.045, -.016), (.050, .052, .056)), .05, True)
    s.add(loft([an + (0, -.03, .01), (an + ba) / 2 + (.004, .0, .02), ba + (.004, .010, .02), ba + (.004, .006, .06)], [.050, .062, .070, .058], [.045, .042, .026, .018], [.05, .045, .028, .020], up=UP, samples=12), .03, True)
    for k, x in enumerate((-.045, -.018, .007, .030, .050)):
        r = (.022, .0165, .0155, .0145, .0135)[k]
        a = ba + (x, .004, .055)
        s.add(capsule(a, a + (x * .15, -.002, .052 - .006 * k), r, r * .85), .012, True)
    s.keep(((lambda p: -p[..., 1]), np.full(3, -9.0), np.full(3, 9.0)), .004)
    hand = human.hand_sculpt(skel, 1.62)
    s.add((hand.__call__, *hand.bounds()), .025, True)

    def detail(p):
        x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
        out = .008 * fbm(p, .14, 3, seed=2) + .0035 * fbm(p, .045, 2, seed=5)
        # Folds of thick hide where the neck meets the hump and across the belly.
        fold = smoothstep(.62, .92, ridged(p * (.6, 1.7, .8), .10, 2, seed=9))
        near = np.exp(-((y - neck[1]) / .10) ** 2) * (x < .25) * (z < .03) + .8 * np.exp(-((y - s1[1] - .04) / .09) ** 2) * (x < .3)
        return out - .007 * fold * near

    return s.displace(detail)


def skull(s, head):
    """Low, flat and forward: all brow and jaw."""
    c = head + (0, .055, .070)
    s.add(ellipsoid(c + (0, .015, -.020), (.080, .075, .098)), .05)
    s.add(tube([c + (0, .030, .076), c + (.036, .034, .068), c + (.070, .018, .030)], [.016, .020, .016]), .018, True)            # brow
    s.add(loft([c + (0, -.030, .030), c + (0, -.040, .085), c + (0, -.043, .112)], [.072, .062, .044], [.048, .042, .026], [.04, .040, .028], up=UP, power=2.4, samples=9), .03)
    s.add(ellipsoid(c + (0, -.078, .070), (.062, .024, .058)), .022)                                                             # under-jaw
    s.add(ellipsoid(c + (0, -.010, .112), (.024, .020, .020)), .014)                                                             # flat nose
    s.cut(ellipsoid(c + (.012, -.018, .128), (.0065, .006, .010)), .005, True)
    s.cut(ellipsoid(c + (.036, .010, .082), (.017, .012, .020)), .010, True)
    s.cut(tube([c + (0, -.061, .124), c + (.034, -.060, .112), c + (.060, -.052, .072)], [.0045, .0055, .005]), .006, True)       # mouth
    s.add(ellipsoid(c + (.080, .005, -.030), (.012, .026, .020), quat.euler(y=-25)), .010, True)                                 # ear


def tusks(head):
    """Large teeth at each side of the mouth."""
    c = head + (0, .055, .070)
    a, b, r, bend = [], [], [], []
    for x, y, z, dy, dx, size in ((.036, -.068, .092, .046, .010, .0090), (.050, -.066, .074, .032, .010, .0078), (.042, -.052, .086, -.032, .006, .0072), (.056, -.056, .058, .022, .008, .0062)):
        for f in (1, -1):
            a.append(c + (x * f, y, z))
            b.append(c + ((x + dx) * f, y + dy, z + .008))
            r.append(size)
            bend.append((.004 * f, 0, .004))
    return a, b, r, bend


def pelt(P, sculpt):
    """Locks of coarse hair on the hump, the back, the breast and the forearms."""
    rng = np.random.default_rng(3)
    st, _neck, el, wr, _s1 = P["spine_top"], P["neck_01"], P["lowerarm_l"], P["wrist_l"], P["spine_01"]
    roots, lean, size = [], [], []

    def patch(count, centre, spread, way, long):
        p = centre + rng.normal(0, 1, (count, 3)) * spread
        roots.append(p)
        lean.append(np.tile(way, (count, 1)) + rng.normal(0, .22, (count, 3)))
        size.append(long * rng.uniform(.65, 1.25, count))

    patch(110, st + (0, .34, -.16), (.16, .09, .09), (0, -.60, -.80), .130)
    patch(60, st + (0, .06, -.24), (.17, .11, .03), (0, -1.0, -.25), .125)
    patch(30, st + (0, .02, .20), (.11, .08, .02), (0, -1.0, .15), .090)
    patch(90, P["pelvis"] + (0, -.01, .03), (.15, .035, .14), (0, -1.0, 0), .190)
    for f in (1, -1):
        patch(36, (el * .55 + wr * .45) * (f, 1, 1), (.09, .05, .05), (f * .55, -.80, -.25), .085)
        patch(20, (P["upperarm_l"] + (.05, .06, 0)) * (f, 1, 1), (.06, .04, .07), (f * .7, -.4, -.5), .100)
    roots, lean, size = np.vstack(roots), np.vstack(lean), np.concatenate(size)
    roots = sculpt.project(roots, 5, .30)
    n = sculpt.gradient(roots)
    ok = np.abs(sculpt(roots)) < .01
    roots, lean, size, n = roots[ok], lean[ok], size[ok], n[ok]
    way = quat.normalize(quat.normalize(lean) + n * .22)
    return roots - n * .008, roots + way * size[:, None], .013 + .05 * size * .1, n * size[:, None] * .12


def build(skel):
    model = Model("humpt_man", skel)
    P = places(skel)
    form = body_sculpt(P, skel)
    model.add(sculpt_part("body", form, skel, "hide", 8200, .009, weight_radii=RADII, smooth=5))
    a, b, r, bend = tusks(P["head"])
    model.add(spikes("tusks", a, b, r, "bone", bend, sides=5, rows=3, bones="head", density=2.0))
    a, b, r, bend = pelt(P, form)
    hair = spikes("pelt", a, b, r, "hair", bend, sides=3, rows=2, density=.8)
    main = {k: v for k, v in RADII.items() if not k[:-5].endswith(("_0",)) and "_0" not in k.replace("spine_0", "").replace("neck_0", "")}
    hair.weights = auto_weights(np.repeat(a, 12, 0), hair.faces, skel, main, smooth=0)
    model.add(hair)
    nails(model, skel, P)
    c = P["head"] + (0, .055, .070)
    s = Sculpt().add(ellipsoid(c + (.036, .009, .0690), (.0085, .0075, .0085)), 0, True)
    v, f = reduce(*s.mesh(.0025), 120)
    model.add(Part("eyes", v, f, "eye", form=s, bones="head", density=2.0))
    return model


def nails(model, skel, P):
    rot, pos = skel.rest_global()
    a, b, r, bend, owner = [], [], [], [], []
    for side, f in (("l", 1), ("r", -1)):
        for finger in ("index", "middle", "ring", "pinky", "thumb"):
            i = skel.index[f"{finger}_03_{side}"]
            way = quat.rotate(rot[i], np.array([0, 1.0, 0]))
            tip = pos[i] + way * (.036 if finger != "thumb" else .032)
            a.append(tip + (0, .004, 0))
            b.append(tip + way * .040 + (0, -.022, 0))
            r.append(.0095)
            bend.append((0, .008, 0))
            owner.append(i)
        for k, x in enumerate((-.045, -.018, .007, .030, .050)):
            tip = (P["ball_l"] + (x * 1.15, .006, .100 - .006 * k)) * (f, 1, 1)
            a.append(tip)
            b.append(tip + (0, -.012, .026))
            r.append(.0085)
            bend.append((0, .003, 0))
            owner.append(skel.index[f"ball_{side}"])
    part = spikes("nails", a, b, r, "claw", bend, sides=4, rows=2)
    part.weights = np.zeros((len(part.verts), len(skel.names)))
    part.weights[np.arange(len(part.verts)), np.repeat(owner, 15)] = 1
    model.add(part)


# -- surfaces ---------------------------------------------------------------

def hide(s):
    """Thick grey-brown hide, scuffed and creased, dark with hair where the hair is thick."""
    p = s.p
    big, mid = fbm(p, .20, 4, seed=1), fbm(p, .05, 3, seed=2)
    d1, d2, ident = cells(p, .0125, 3)
    plates = 1 - smoothstep(.03, .22, d2 - d1)
    crease = smoothstep(.72, .95, ridged(p * (1, 1.3, 1), .028, 3, seed=5))
    s.height += -.0008 * plates - .0014 * crease + .0012 * mid
    color = np.tile((.135, .108, .088), (len(p), 1)) * (1 + .30 * big + .18 * mid + .10 * (ident - .5))[:, None]
    color = mix(color, (.24, .20, .165), .55 * np.clip(s.edge * (1.1 + mid), 0, 1))
    color *= (1 - .45 * plates * .5 - .5 * crease - .55 * s.cavity)[:, None]
    arm = np.abs(p[:, 0]) > .42
    back = smoothstep(.25, -.5, s.n[:, 2]) * smoothstep(1.0, 1.25, p[:, 1])
    where = np.clip(back + .85 * smoothstep(.55, .70, np.abs(p[:, 0])) * smoothstep(-.4, .4, s.n[:, 1]) * (np.abs(p[:, 0]) < .98)
                    + .8 * smoothstep(.12, .2, p[:, 2]) * smoothstep(1.0, 1.15, p[:, 1]) * (np.abs(p[:, 0]) < .2) * (p[:, 1] < 1.45)
                    + .6 * smoothstep(1.0, .8, p[:, 1]) * smoothstep(.35, .5, p[:, 1]), 0, 1)
    where = np.clip(where + .8 * big * where, 0, 1)
    along = np.where(arm[:, None], p * (1.0, 9, 9), p * (9, 1.0, 9))
    strands = fbm(along, .011, 2, seed=8)
    s.height += .0016 * where * strands
    color = mix(color, np.array((.036, .027, .021)) * (1 + .8 * strands)[:, None], .85 * where)
    s.color, s.rough = color, np.clip(.72 + .12 * mid + .12 * where - .12 * s.edge, .4, 1)


def hair(s):
    t, tint = s.st[:, 0], np.sin(s.st[:, 1] * 12.9898) * .5 + .5
    s.color = np.array((.040, .029, .022)) * (.55 + .9 * t + .5 * tint)[:, None]
    s.height += .0006 * np.sin(s.st[:, 3] * 2 * np.pi * 6)
    s.rough[:] = .8


def bone(s):
    t = s.st[:, 0]
    s.color = mix(np.tile((.40, .32, .21), (len(t), 1)), (.13, .08, .045), smoothstep(.5, 0, t))
    s.rough[:] = .35


def claw(s):
    s.color = np.tile((.055, .046, .040), (len(s.p), 1)) * (1 + s.st[:, :1])
    s.rough[:] = .4


def eye(s):
    """They shine like the eyes of beasts."""
    s.color = np.tile((.30, .20, .06), (len(s.p), 1))
    s.rough[:] = .1
    s.glow[:] = 1.0


SHADERS = {"hide": hide, "hair": hair, "bone": bone, "claw": claw, "eye": eye}
MATERIALS = {"main": dict(emissive=(1.0, .70, .28), strength=1.0)}
PACK = "CONVEX"          # hundreds of small cones pack slowly otherwise
TEXTURES = dict(size=2048, reach=.40, edge=.012, cavity=.03, sizes={"emission": 512})


def motion(model, m2m):
    from . import humpt_man_motion

    return humpt_man_motion.make(model, m2m)
