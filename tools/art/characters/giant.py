"""A giant of the Kilns, 6.2 m: put together wrong and burnt hard.

One arm reaches its shin and the other barely its hip; the neck grows out of the
wrong side of the chest. Built at the size of a man and then enlarged.
"""

from __future__ import annotations

import numpy as np

from lib import human_rig, quat
from lib.model import Model, Part, auto_weights, spikes
from lib.noise import cells, fbm, ridged, smoothstep
from lib.paint import mix
from lib.sdf import Sculpt, box, capsule, ellipsoid, loft, tube

from . import human
from .human import ramp, reduce, sculpt_part

UP = (0, 1, 0)
SCALE = 3.42
FINGERS = ("index", "middle", "ring", "pinky", "thumb")
LENGTHS = {"calf": .92, "foot": .80, "ball": 1.20, "thigh": (1.45, 1.0, 1.0), "spine_01": 1.10, "spine_02": 1.18, "spine_top": 1.12, "clavicle": 1.15,
           "upperarm_l": 1.55, "lowerarm_l": 1.25, "wrist_l": 1.55, "hand_l": 1.6, "upperarm_r": 1.30, "lowerarm_r": .92, "wrist_r": .95, "hand_r": 1.15,
           **{f"{f}_0{k}_l": 1.65 for f in FINGERS for k in (1, 2, 3)}, **{f"{f}_0{k}_r": 1.15 for f in FINGERS for k in (1, 2, 3)}}
RADII = human.radii(True, {"spine_top": .25, "spine_02": .20, "spine_01": .18, "pelvis": .19, "neck_01": .10, "head": .11,
                           "clavicle_l": .15, "upperarm_l": .12, "lowerarm_l": .11, "wrist_l": .08, "clavicle_r": .12, "upperarm_r": .085, "lowerarm_r": .065, "wrist_r": .05,
                           **{f"{b}_{s}": r for s in "lr" for b, r in (("thigh", .14), ("calf", .10), ("foot", .08), ("ball", .07))},
                           **{f"{f}_0{k}_l": .028 for f in FINGERS for k in (1, 2, 3)}, **{f"{f}_0{k}_r": .018 for f in FINGERS for k in (1, 2, 3)}})


def skeleton(m2m):
    skel = human_rig.reshaped(m2m, LENGTHS)
    rot, _ = skel.rest_global()
    for bone, parent, offset in (("neck_01", "spine_top", (-.095, .175, .070)), ("head", "neck_01", (-.030, .080, .095))):
        skel.rest_t[skel.index[bone]] = quat.rotate(quat.inv(rot[skel.index[parent]]), np.array(offset))
    return skel


def body_sculpt(P, skel):
    s = Sculpt()
    pel, s1, s2, st, neck, head = (P[n] for n in ("pelvis", "spine_01", "spine_02", "spine_top", "neck_01", "head"))
    # A trunk like a sack of stones, leaning towards the heavy arm.
    s.add(loft([pel + (-.01, -.09, .03), pel + (0, .04, .05), s1 + (.02, .05, .07), s2 + (.02, .03, .05), st + (.03, .05, .01), st + (.05, .19, -.03)],
               [.175, .215, .245, .235, .290, .230], [.12, .175, .225, .190, .175, .125], [.13, .150, .140, .155, .195, .165], up=(0, 0, 1), power=2.2, samples=24), 0)
    s.add(ellipsoid(st + (.175, .185, -.075), (.225, .165, .185), quat.euler(z=-14)), .09)                         # the great shoulder
    s.add(ellipsoid(st + (-.150, .110, -.060), (.150, .110, .130), quat.euler(z=20)), .07)
    s.add(ellipsoid(st + (.120, .010, .120), (.140, .115, .070)), .05)
    s.add(ellipsoid(st + (-.115, -.020, .115), (.115, .095, .060)), .05)
    s.add(tube([st + (.02, .25, -.17), s2 + (.045, .02, -.17), s1 + (-.02, .0, -.13), pel + (.01, .02, -.12)], [.050, .042, .040, .045]), .045)     # crooked spine
    s.add(loft([neck + (.03, -.05, -.07), neck + (0, .02, .0), head + (0, .02, .0)], [.140, .105, .080], [.10, .085, .070], [.13, .10, .080], up=(0, .6, 1), samples=8), .07)
    skull(s, head)
    for side, k, (a, f, w) in (("l", 1, (.112, .118, .082)), ("r", -1, (.078, .066, .045))):
        sh, el, wr = P[f"upperarm_{side}"], P[f"lowerarm_{side}"], P[f"wrist_{side}"]
        x = lambda d: np.array([d * k, 0, 0])
        s.add(loft([sh - x(.04), sh + x(.10), (sh + el) / 2, el], [a, a, a * .84, a * .72], [a, a * 1.04, a * .84, a * .70], [a * .96, a * .92, a * .80, a * .74], up=UP, samples=15), .07)
        s.add(loft([el - x(.03), el + x(.11), (el + wr) / 2 + x(.05), wr], [f * .74, f, f * .86, w], [f * .72, f * .92, f * .78, w * .85], [f * .72, f * .92, f * .74, w * .80], up=UP, samples=15), .045)
        s.add(ellipsoid(el - x(.01) + (0, -.01, -.045 * a / .1), (.055 * a / .1, .050 * a / .1, .045 * a / .1)), .03)
    for k in (1, -1):
        f = np.array([k, 1, 1])
        hip, kn, an, ba = (P[f"{n}_l"] * f for n in ("thigh", "calf", "foot", "ball"))
        s.add(ellipsoid(pel + (k * .105, -.03, -.045), (.120, .130, .115)), .07)
        s.add(loft([hip + (0, .05, 0), hip + (k * .02, -.12, .01), (hip + kn) / 2 + (k * .02, -.03, .012), kn], [.140, .145, .118, .095], [.135, .135, .112, .092], [.14, .135, .108, .084], up=(0, 0, 1), samples=15), .07)
        s.add(loft([kn + (0, .02, 0), kn + (0, -.10, -.015), (kn + an) / 2 + (0, -.04, -.01), an + (0, .01, 0)], [.092, .098, .080, .074], [.090, .078, .068, .072], [.082, .110, .080, .072], up=(0, 0, 1), samples=15), .04)
        s.add(ellipsoid(kn + (0, .005, .055), (.055, .060, .040)), .035)
        s.add(loft([an + (0, -.01, -.05), an + (0, -.04, .03), ba + (k * .005, .018, .03), ba + (k * .006, .012, .095)], [.075, .088, .100, .080], [.075, .060, .038, .024], [.06, .055, .040, .030], up=UP, samples=12), .04)
        for j, q in enumerate((-.066, -.022, .022, .062)):
            r = (.032, .027, .025, .022)[j]
            a_ = ba + (k * q, .008, .085)
            s.add(capsule(a_, a_ + (k * q * .15, -.004, .055 - .008 * j), r, r * .85), .016)
    s.keep(((lambda p: -p[..., 1]), np.full(3, -9.0), np.full(3, 9.0)), .005)
    big = human.hand_sculpt(skel, 2.25, "l")
    small = hand_right(skel)
    s.add((big.__call__, *big.bounds()), .035).add((small.__call__, *small.bounds()), .025)

    def detail(p):
        out = .012 * fbm(p, .16, 3, seed=2)
        d1, d2, ident = cells(p, .085, 4, .95)
        # Burnt plates with deep joints between them, thickest on the arms and shoulders.
        crust = ramp(np.abs(p[..., 0]), .12, .34) + ramp(p[..., 1], 1.32, 1.48) * (p[..., 2] < .05) + .6 * ramp(p[..., 1], .55, .20)
        joint = 1 - smoothstep(.02, .16, d2 - d1)
        out += np.clip(crust, 0, 1) * (.007 * (ident - .3) - .013 * joint)
        fold = smoothstep(.62, .92, ridged(p * (.6, 1.7, .8), .11, 2, seed=9)) * np.exp(-((p[..., 1] - s1[1] - .10) / .10) ** 2)
        return out - .010 * fold

    return s.displace(detail)


def hand_right(skel):
    """The left-hand sculpt is built on +X; this is its smaller mirror on the right-hand bones."""
    rot, pos = skel.rest_global()
    at = lambda n: pos[skel.index[f"{n}_r"]]
    s = Sculpt()
    wrist = at("wrist")
    s.add(capsule(wrist + (.03, 0, 0), wrist + (-.03, 0, 0), .040, .038))
    s.add(box(wrist + (-.066, -.003, .0), (.052, .022, .054), round_=.021), .02)
    for f, r in (("index", .017), ("middle", .0175), ("ring", .016), ("pinky", .0145)):
        a, b, c = at(f + "_01"), at(f + "_02"), at(f + "_03")
        tip = c + quat.rotate(rot[skel.index[f"{f}_03_r"]], np.array([0, .028, 0.]))
        s.add(capsule(a + (.02, 0, 0), a, r * 1.1), .014).add(capsule(a, b, r * 1.08, r), .008).add(capsule(b, c, r, r * .95), .004).add(capsule(c, tip, r * .95, r * .8), .004)
    a, b, c = at("thumb_01"), at("thumb_02"), at("thumb_03")
    tip = c + quat.rotate(rot[skel.index["thumb_03_r"]], np.array([0, .030, 0.]))
    s.add(capsule(a, b, .023, .019), .016).add(capsule(b, c, .019, .0175), .006).add(capsule(c, tip, .0175, .015), .004)
    return s


def skull(s, head):
    """Small, long in the jaw, one side slipped; the eyes too deep to see but for a glint."""
    c = head + (0, .062, .050)
    lean = quat.euler(z=13, y=-6)
    at = lambda x, y, z: c + quat.rotate(lean, np.array([x, y, z], float))
    s.add(ellipsoid(at(0, .020, -.018), (.078, .082, .092), lean), .045)
    s.add(tube([at(-.070, .022, .034), at(-.034, .034, .070), at(0, .028, .080), at(.036, .038, .068), at(.072, .018, .028)], [.016, .021, .017, .022, .016]), .02)
    s.add(loft([at(0, -.030, .020), at(.004, -.075, .062), at(.012, -.112, .080)], [.068, .058, .040], [.045, .036, .026], [.045, .040, .030], up=(0, .4, 1), power=2.3, samples=9), .035)
    s.add(ellipsoid(at(.002, -.012, .088), (.020, .028, .018), lean), .014)
    for x in (-.034, .035):
        s.cut(ellipsoid(at(x, .008, .080), (.021, .017, .030), lean), .010)
    s.cut(tube([at(-.046, -.066, .060), at(-.018, -.074, .094), at(.018, -.082, .098), at(.052, -.072, .066)], [.006, .010, .012, .007]), .008)
    for x, k in ((-.078, 1), (.080, -1)):
        s.add(ellipsoid(at(x, -.004, -.025), (.013, .032, .022), quat.euler(y=25 * k, z=13)), .012)


def bristles(P, form):
    """Haired like a crab: single thick hairs standing out of the crust."""
    rng = np.random.default_rng(6)
    roots, size = [], []
    for centre, spread, count, long in ((P["spine_top"] + (.12, .26, -.16), (.19, .09, .08), 90, .115), (P["spine_top"] + (0, -.05, -.24), (.18, .14, .03), 40, .085),
                                        ((P["lowerarm_l"] * .55 + P["wrist_l"] * .45), (.14, .08, .08), 70, .095), ((P["lowerarm_r"] * .6 + P["wrist_r"] * .4), (.08, .04, .04), 22, .055),
                                        (P["calf_l"] + (0, -.10, .0), (.06, .11, .07), 26, .060), (P["calf_r"] + (0, -.10, .0), (.06, .11, .07), 26, .060)):
        roots.append(centre + rng.normal(0, 1, (count, 3)) * spread)
        size.append(long * rng.uniform(.5, 1.3, count))
    roots, size = np.vstack(roots), np.concatenate(size)
    roots = form.project(roots, 5, .35)
    n = form.gradient(roots)
    ok = np.abs(form(roots)) < .012
    roots, size, n = roots[ok], size[ok], n[ok]
    way = quat.normalize(n * .85 + (0, -.55, -.15) + rng.normal(0, .18, n.shape))
    return roots - n * .006, roots + way * size[:, None], .0048 + .018 * size, n * size[:, None] * .14


def build(skel):
    model = Model("giant", skel)
    _, pos = skel.rest_global()
    P = {n: pos[i] for i, n in enumerate(skel.names)}
    form = body_sculpt(P, skel)
    model.add(sculpt_part("body", form, skel, "crust", 9000, .0105, weight_radii=RADII, smooth=6))
    a, b, r, bend = bristles(P, form)
    hair = spikes("bristles", a, b, r, "hair", bend, sides=3, rows=2, density=.7)
    hair.weights = auto_weights(np.repeat(a, 12, 0), hair.faces, skel, {k: v for k, v in RADII.items() if not any(k.startswith(f) for f in FINGERS)}, smooth=0)
    model.add(hair)
    c, lean = P["head"] + (0, .062, .050), quat.euler(z=13, y=-6)
    s = Sculpt()
    for x in (-.034, .035):
        s.add(ellipsoid(c + quat.rotate(lean, np.array([x, .007, .064])), (.0085,) * 3), 0)
    v, f = reduce(*s.mesh(.0025), 100)
    model.add(Part("eyes", v, f, "eye", form=s, bones="head", density=1.5))
    return model


# -- surfaces ---------------------------------------------------------------

def crust(s):
    """Clinker and scar: black scale over red-brown hide, with old heat asleep in the deepest joints."""
    p = s.p
    big, mid, fine = fbm(p, .22, 4, seed=1), fbm(p, .05, 3, seed=2), fbm(p, .012, 3, seed=3)
    d1, d2, ident = cells(p, .085, 4, .95)
    joint = 1 - smoothstep(.015, .10, d2 - d1)
    e1, e2, _ = cells(p, .020, 9)
    craze = 1 - smoothstep(.02, .14, e2 - e1)
    where = np.clip(ramp(np.abs(p[:, 0]), .12, .34) + ramp(p[:, 1], 1.32, 1.48) * (p[:, 2] < .05) + .6 * ramp(p[:, 1], .55, .20) + .35 * big, 0, 1)
    s.height += -.0016 * craze * where + .0022 * mid + .0008 * fine
    skin = np.tile((.120, .080, .062), (len(p), 1)) * (1 + .3 * big + .2 * mid)[:, None]
    skin = mix(skin, (.22, .145, .110), .5 * np.clip(s.edge + .3 * mid, 0, 1))
    scale = np.tile((.036, .032, .031), (len(p), 1)) * (.7 + .8 * ident + .5 * mid)[:, None]
    scale = mix(scale, (.150, .135, .125), .55 * np.clip(s.edge * (1 + fine), 0, 1) + .25 * smoothstep(.25, .6, fine))     # ash on the raised parts
    color = mix(skin, scale, where)
    color *= (1 - .55 * joint * where - .3 * craze * where - .5 * s.cavity)[:, None]
    s.color = color
    s.rough = np.clip(.80 + .1 * fine - .18 * where * (1 - joint) * smoothstep(-.2, .4, mid), .4, 1)
    # Heat: only in some of the joints, and mostly in the hands that feed the kilns.
    hands = ramp(p[:, 0], .75, 1.10) + .7 * ramp(-p[:, 0], .62, .80)
    alive = smoothstep(.10, .55, fbm(p, .17, 2, seed=17) + .45 * hands)
    core = (1 - smoothstep(.0, .045, d2 - d1)) * where * alive
    s.glow = np.stack([core, core * (.18 + .30 * core), core ** 2 * .06], 1) * (.35 + .65 * np.clip(hands, 0, 1))[:, None]


def hair(s):
    s.color = np.array((.030, .024, .022)) * (.6 + 1.6 * s.st[:, :1])
    s.rough[:] = .5


def eye(s):
    s.color = np.tile((.30, .10, .03), (len(s.p), 1))
    s.rough[:] = .15
    s.glow = np.tile((1.0, .42, .12), (len(s.p), 1))


SHADERS = {"crust": crust, "hair": hair, "eye": eye}
MATERIALS = {"main": dict(emissive=(1.0, 1.0, 1.0), strength=1.6)}
PACK = "CONVEX"          # hundreds of small cones pack slowly otherwise
TEXTURES = dict(size=2048, reach=.40, edge=.014, cavity=.03)


def proportions(p):
    return p * SCALE


def motion(model, m2m):
    from . import giant_motion

    return giant_motion.make(model, m2m)
