"""The Master Monstruwacan: old, dry, kind. Layered robes to the floor, a chain of instruments, a brass staff.

The staff is the mesh `monstruwacan_staff`, held by the bone hand_r.
"""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.model import Model, Tube, plate
from lib.noise import fbm, smoothstep
from lib.paint import cloth, metal, mix
from lib.sdf import Sculpt, catmull, ellipsoid, half_space, tube

from . import face, garments, human, wanderer
from .human import ramp, sculpt_part

LOOK = face.Look(jaw=.003, chin=.003, cheek=-.003, nose=.0055, brow=.0045, lips=.62, neck=.045, skin=(.345, .235, .180), lip_colour=(.24, .125, .10),
                 hair=(.42, .41, .39), iris=(.11, .13, .15), age=1.0)
SKIRT = dict(chains=8, joints=(.22, .44, .66, .85, 1.0))
TORSO = dict(human.TORSO, across=[.150, .154, .136, .128, .140, .150, .136, .062], front=[.094, .100, .098, .090, .094, .094, .074, .050])


def beard_sculpt():
    """A long forked beard and a fringe of white hair under a close cap."""
    s, rng = Sculpt(), np.random.default_rng(2)
    paths = []

    def lock(points, radii, flat=(1, .6)):
        s.add(tube(points, radii, samples=20, flat=flat, up=(0, .2, 1)), .0045)
        paths.append(catmull(points, 40))

    for k in np.linspace(-1, 1, 15):
        j = rng.normal(0, 1, 5)
        a = np.array([k * .056, 1.668 - .044 * (1 - abs(k) ** 1.6), .076 - .070 * abs(k) ** 1.7])
        end = 1.375 + .085 * abs(k) + .016 * j[0]
        fork = np.sign(k) * .020 * (1 - abs(k))
        lock([a, a + (k * .010, -.045, .012), (k * .052 + fork, 1.540 + .02 * abs(k), .092 - .030 * abs(k)), (k * .036 + fork * 1.4 + .006 * j[1], 1.450 + .03 * abs(k), .108 - .02 * abs(k)),
              (k * .016 + fork * 1.8 + .010 * j[2], end, .098)], [.0085, .0120, .0125, .0100, .0018])
    for k in (-1, 1):
        lock([(k * .004, 1.6640, .096), (k * .022, 1.6580, .092), (k * .036, 1.6350, .082), (k * .040, 1.5950, .080), (k * .034, 1.5550, .088)], [.0048, .0072, .0074, .0056, .0014])
        for h in np.linspace(0, 1, 7):
            j = rng.normal(0, 1, 3)
            a = np.array([k * (.0775 - .046 * h ** 2), 1.722 - .010 * h, -.012 - .088 * h ** .8])
            lock([a, a + (k * .012, -.040, -.006), a + (k * (.014 + .004 * j[0]), -.085, -.004 - .010 * h), a + (k * (.006 + .008 * j[1]), -.125 - .012 * j[2], .002 - .012 * h)], [.0095, .0125, .0100, .0018])
    s.displace(lambda p: .0010 * fbm(p * (1, .25, 1), .010, 2, seed=5))
    points = np.vstack(paths)
    way = np.vstack([quat.normalize(np.gradient(q, axis=0)) for q in paths])

    def direction(p):
        from scipy.spatial import cKDTree

        return way[cKDTree(points).query(p)[1]]

    return s, direction


def cap_sculpt():
    s = Sculpt().add(ellipsoid((0, 1.752, -.017), (.0800, .0905, .0985)), 0)
    s.keep(half_space((0, 1.7690, .050), (0, -.93, .36)), .003)
    s.add(tube([(np.sin(a) * .0795, 1.7600 - .0165 * np.cos(a) + .006, np.cos(a) * .0965 - .0155) for a in np.linspace(-np.pi, np.pi, 33)], [.0042] * 33, samples=64), .002)
    s.add(ellipsoid((0, 1.8440, -.017), (.008, .006, .008)), .003)
    return s


def staff_parts(model, skel):
    """As tall as his shoulder, topped with a small watching-glass in a brass ring."""
    from props.diskos import lathe

    rot, pos = skel.rest_global()
    i = skel.index["hand_r"]

    def seat(part):
        part.verts = pos[i] + quat.rotate(rot[i], part.verts)
        part.normals = quat.rotate(rot[i], part.normals)
        part.bones, part.node = "hand_r", "staff"
        return model.add(part)

    rod = [(.0005, -1.055), (.011, -1.045), (.014, -1.010), (.0105, -.995), (.0105, -.400), (.0125, -.392), (.0125, -.380), (.0105, -.372), (.0110, .190), (.0150, .200), (.0165, .214),
           (.0150, .228), (.0100, .240), (.0085, .280)]
    seat(lathe("rod", rod, "brass", 10, density=1.4))
    centre = np.array([0, .345, 0])
    a = np.linspace(0, 2 * np.pi, 33)
    ring = centre + np.stack([0 * a, np.cos(a) * .062, np.sin(a) * .062], 1)
    seat(wanderer.ribbon("ring", ring, quat.normalize(ring - centre), .0085, .0070, {"hand_r": 1.0}, "brass", density=2.0))
    lens = lathe("lens", [(.0005, .0115), (.022, .0095), (.042, .0050), (.0555, .0), (.042, -.0050), (.022, -.0095), (.0005, -.0115)], "glass", 24, axis="x", density=2.0)
    lens.verts = lens.verts + centre
    seat(lens)


def chain(model, skel):
    """Over both shoulders to the breast: links, and small brass instruments at the end."""
    from props.diskos import lathe

    path = catmull([(-.118, 1.495, -.085), (-.128, 1.512, -.040), (-.112, 1.490, .030), (-.080, 1.400, .098), (-.040, 1.310, .124), (0, 1.262, .131),
                    (.040, 1.310, .124), (.080, 1.400, .098), (.112, 1.490, .030), (.128, 1.512, -.040), (.118, 1.495, -.085)], 110)
    out = quat.normalize(path - (0, 1.40, -.045))
    path = path + out * .016
    model.add(wanderer.ribbon("chain", path, out, .0085, .0042, {"spine_top": 1.0}, "chain", density=2.0))
    for k, (x, y, r) in enumerate(((0, 1.205, .030), (-.060, 1.300, .017), (.060, 1.300, .017))):
        disc = lathe(f"dial_{k}", [(.0005, .010), (r * .78, .0095), (r * .80, .0125), (r, .0115), (r * 1.02, .0), (r * .9, -.004)], "dial", 24, axis="y", density=3.0)
        turn = quat.euler(x=84)
        disc.verts = quat.rotate(turn, disc.verts) + (x, y, .150 - .10 * abs(x))
        disc.normals = quat.rotate(turn, disc.normals)
        disc.bones = {"spine_top": .8, "spine_02": .2}
        disc.data["radius"] = r
        model.add(disc)


def build(skel):
    model = Model("monstruwacan", skel)
    face.add_eyelids(skel)
    hand = sculpt_part("hand_l", human.hand_sculpt(skel, .92), skel, "skin", 1000, .0030, weight_radii=human.radii(True), smooth=3, density=1.2)
    model.add(hand)
    model.add_mirrored(hand)
    head = sculpt_part("head", face.head_sculpt(LOOK), skel, "skin", 3800, .0026, weight_radii={"head": .10, "neck_01": .05, "spine_top": .10}, smooth=8, density=4.0,
                       bounds=(np.array([-.13, 1.455, -.14]), np.array([.13, 1.845, .12])))
    over = head.verts[:, 1] > 1.59
    head.weights[over] = 0
    head.weights[over, skel.index["head"]] = 1
    model.add(head)
    for part in face.eyes(skel):
        model.add(part)
        model.add_mirrored(part)
    form, flow = beard_sculpt()
    beard = sculpt_part("beard", form, skel, "hair", 3400, .0034, weight_radii={"head": .10, "neck_01": .07, "spine_top": .10}, density=2.4,
                        bounds=(np.array([-.13, 1.33, -.16]), np.array([.13, 1.76, .16])))
    beard.data["flow"] = flow
    loose = ramp(beard.verts[:, 1], 1.60, 1.42) * .45
    beard.weights = np.zeros((len(beard.verts), len(skel.names)))
    beard.weights[:, skel.index["head"]] = 1 - loose
    beard.weights[:, skel.index["spine_top"]] = loose
    model.add(beard)
    model.add(sculpt_part("cap", cap_sculpt(), skel, "cap", 700, .0035, bones="head", density=2.0))

    robe = garments.bodice(TORSO, .022, .715, .046, neck=.070, low=1.020, bust=0, arm=.050)
    model.add(sculpt_part("bodice", robe, skel, "robe", 2600, .006, weight_radii=human.radii(), material="cloth", smooth=8,
                          bounds=(np.array([-.78, 1.01, -.26]), np.array([.78, 1.56, .18]))))
    garments.skirt(model, skel, "skirt", top=1.055, length=1.06, hem_radius=.34, paint="robe", pleats=15, nv=54, frames=75, mass=.5, rows=24, waist=(.150, .108), bust=1.12, **SKIRT)
    waist = Tube([(0, 1.015, -.006), (0, 1.050, -.004), (0, 1.085, -.002)], [.176, .170, .166], [.132, .130, .126], [.128, .122, .116], (0, 0, 1), 2.1)
    model.add(plate("girdle", lambda th, t: waist(th, t), (-180, 180), (0, 1), 24, 5, .005, paint="girdle", closed=True, lip=.008, bones={"pelvis": .6, "spine_01": .4}, inside=(0, 1.05, 0)))
    garments.mantle(model, skel, length=1.44, around=300, scale=(1.10, 1.12), paint="mantle", collar=.034, frames=80, cells=(35, 24))
    chain(model, skel)
    staff_parts(model, skel)
    return model


# -- surfaces ---------------------------------------------------------------

def _sheet(s, scale=(2.0, 1.1)):
    """Cloth coordinates in metres, whatever the part measures in."""
    if s.name in ("skirt", "cloak"):
        size = s.part.data.get("size", scale)
        s.st = np.stack([s.st[:, 0] * size[0], s.st[:, 1] * size[1]], 1)


def robe(s):
    keep = s.st
    _sheet(s)
    cloth(s, (.115, .112, .108), weave=.0014, seed=131, coarse=.9, faded=(.19, .185, .175))
    if s.name == "skirt":
        up = (1 - keep[:, 1]) * 1.06
        s.color = mix(s.color, (.26, .155, .045), .8 * ((np.abs(up - .070) < .0035) | (np.abs(up - .055) < .0012)))
        s.color = mix(s.color, (.060, .052, .046), .6 * smoothstep(.10, 0, up))


def mantle(s):
    """Heavy blue-black wool, a woven band down both front edges with the Tower's signs in it."""
    keep = s.st.copy()
    _sheet(s, (2.4, 1.44))
    cloth(s, (.034, .038, .050), weave=.0022, seed=141, coarse=1.5, faded=(.075, .080, .094))
    if s.name != "cloak":
        return
    lining = (keep[:, 2] > .5) & (keep[:, 2] < 1.5)
    s.color[lining] = mix(s.color[lining], (.14, .115, .080), .6)
    edge = np.minimum(keep[:, 0], 1 - keep[:, 0]) * 2.4
    along = keep[:, 1] * 1.44
    inside = (edge > .022) & (edge < .082) & ~lining
    a, b = (edge - .052) / .030, (along / .075) % 1 * 2 - 1
    sign = np.where(np.floor(along / .075) % 2 == 0, np.maximum(np.abs(a) * 1.25 + b * .5 - .35, -b - .62), np.abs(np.hypot(a, b) - .52) - .10)
    lines = (np.abs(edge - .022) < .0016) | (np.abs(edge - .082) < .0016)
    gold = np.clip(((np.abs(sign) < .11) & inside) | (lines & ~lining), 0, 1) * (.7 + .3 * np.sin(along / .0011) ** 2)
    s.color = mix(s.color, (.33, .215, .070), .85 * gold)
    s.rough = s.rough - .25 * gold
    s.height += .0006 * gold


def girdle(s):
    cloth(s, (.150, .062, .032), weave=.0016, seed=151, coarse=1.2, faded=(.24, .12, .06))


def cap(s):
    cloth(s, (.030, .033, .044), weave=.0010, seed=161, coarse=.7, faded=(.07, .075, .09))
    rim = s.p[:, 1] < 1.752 + .0165
    s.color = mix(s.color, (.30, .195, .065), .7 * (rim & (np.sin(np.arctan2(s.p[:, 0], s.p[:, 2]) * 60) > -.3)))


def brass(s):
    metal(s, base=(.36, .235, .095), bright=(.74, .56, .30), rough=.36, seed=171, hammer=.4, wear=.8, dirt=.9)


def chain_shade(s):
    brass(s)
    link = (s.st[:, 0] / .0125) % 1
    hole = np.hypot((link - .5) * 1.5, s.st[:, 1] / .0085 * .9)
    s.height += .0016 * np.sqrt(np.clip(1 - (hole / .75) ** 2, 0, 1)) - .0022 * smoothstep(.34, .22, hole)
    s.color *= (1 - .75 * np.maximum(smoothstep(.34, .22, hole), smoothstep(.72, .85, hole)))[:, None]


def dial(s):
    """Small faces: a scale of ticks and one hand."""
    brass(s)
    a, y = s.st[:, 0], s.st[:, 1]
    q = quat.rotate(quat.inv(quat.euler(x=84)), s.p - np.array({"dial_0": (0, 1.205, .150), "dial_1": (-.060, 1.300, .144), "dial_2": (.060, 1.300, .144)}[s.name]))
    r = np.hypot(q[:, 0], q[:, 2]) / s.data["radius"]
    flat = (r < .77) & (y > .008)
    s.color[flat], s.metal[flat], s.rough[flat] = (.40, .37, .30), 0, .35
    tick = flat & (r > .58) & (r < .72) & (np.abs(((a / (2 * np.pi) * 24) % 1) - .5) > .40)
    hand = flat & (np.abs(q[:, 0] * .8 + q[:, 2] * .6) < .0013) & (q[:, 2] * .8 - q[:, 0] * .6 > -.004) & (r < .56)
    s.color[tick | hand] = (.02, .018, .016)


def glass(s):
    s.color = np.tile((.10, .125, .13), (len(s.p), 1)) * (1 + .5 * fbm(s.p, .03, 2))[:, None]
    s.rough[:] = .06
    s.glow[:] = .25


SHADERS = {"skin": face.skin_shader(LOOK), "eye": face.eye_shader(LOOK), "hair": face.hair_shader((.40, .39, .37), .5), "robe": robe, "mantle": mantle, "girdle": girdle, "cap": cap,
           "brass": brass, "chain": chain_shade, "dial": dial, "glass": glass}
MATERIALS = {"main": dict(emissive=(.65, .85, 1.0), strength=.6), "cloth": dict(metallic=0.0, double_sided=True), "cloak": dict(metallic=0.0)}


def proportions(p):
    """1.76 m; he was taller once."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    crown = ramp(y, 1.50, 1.60)
    out = np.stack([x * (1 + .03 * crown * (np.abs(x) < .2)), y * .995, z * (1 + .03 * crown)], -1)
    return out * .965


def bake_pose(model):
    return wanderer.bake_pose(model)


def motion(model, m2m):
    from . import monstruwacan_motion

    return monstruwacan_motion.make(model, m2m)
