"""Cloth that several characters wear: full skirts, close bodices and mantles, all really draped."""

from __future__ import annotations

import numpy as np

from lib.cloth import Drape, drape
from lib.noise import fbm
from lib.sdf import Sculpt, capsule, catmull, ellipsoid, half_space, loft, tube

from . import human, wanderer
from .human import ramp, reduce, sculpt_part

UP = (0, 1, 0)
GROUND = np.array([[-9, 0, -9], [9, 0, -9], [9, 0, 9], [-9, 0, 9.0]]), np.array([[0, 2, 1], [0, 3, 2]])


def skirt(model, skel, name, *, top, length, hem_radius, paint, chains, joints, pleats, hem=None, columns=(), nu=120, nv=44, frames=70, mass=.35, density=.9,
          thickness=.004, rows=20, waist=(.118, .078), material="cloth", bust=1.0):
    """A full skirt, closed round the waist, really draped, on a ring of cloak_<name>_<chain>_<n> bones.

    joints: fractions of the length where the bones begin; the last is the hem.
    """
    legs = Sculpt()
    legs.add(loft([(0, 1.12, -.004), (0, 1.00, -.008), (0, .90, -.012), (0, .78, -.006), (0, .55, .004), (0, .25, -.012), (0, .02, -.01)],
                  *(np.array(r) * bust for r in ([.112, .142, .172, .180, .168, .160, .165], [.072, .086, .096, .100, .092, .085, .12], [.074, .094, .118, .108, .088, .090, .10])),
                  up=(0, 0, 1), power=2.3))
    body = reduce(*legs.mesh(.014), 2600)
    u, v = np.meshgrid(np.arange(nu) / nu, np.linspace(0, 1, nv), indexing="ij")
    a = 2 * np.pi * u + np.pi
    wave = 1 + (.13 * np.sin(a * pleats) + .05 * np.sin(a * pleats * 1.7 + 1)) * ramp(v, .04, .35)
    across = (waist[0] + (hem_radius - waist[0]) * v) * wave
    deep = (waist[1] + (hem_radius * .92 - waist[1]) * v) * wave
    start = np.stack([np.sin(a) * across, top - length * .88 * v, -.004 + np.cos(a) * deep], -1)
    pinned = np.zeros((nu, nv), bool)
    pinned[:, 0] = True
    settled = drape(start, pinned, [body, GROUND], frames=frames, mass=mass, stiffness=18, bend=.7, thickness=.010, friction=2, quality=5, closed=True)
    sheet = Drape(settled, .7, closed=True)
    for c in range(chains):
        points = sheet.at(np.full(len(joints), (c + .5) / chains), np.array(joints))
        for k in range(len(joints) - 1):
            parent = "pelvis" if k == 0 else f"cloak_{name}_{c}_{k}"
            skel.add(f"cloak_{name}_{c}_{k + 1}", parent, points[k], points[k + 1] - points[k], (0, 0, -1) if abs(points[k][0]) > .02 else (1, 0, 0))
    test = np.linspace(0, 1, 40), np.full(40, .12)
    inward = np.sum(sheet.normal(*test) * (sheet.at(*test) - (0, 1.0, -.004)) * (1, 0, 1)) < 0
    across_ = np.unique(np.concatenate([np.linspace(0, 1, 61), columns]))
    part = sheet.sheet(name, 0, 0, thickness, paint, material=material, flip=bool(inward), hem=hem, u=across_, v=np.linspace(0, 1, rows), density=density)
    part.data["size"] = (2 * np.pi * hem_radius * .8, length)
    w = np.zeros((len(part.verts), len(skel.names)))
    u, v = part.st[:, 0], part.st[:, 1]
    held = 1 - ramp(v, joints[0] - .08, joints[0] + .08)
    w[:, skel.index["pelvis"]] = held
    c = u * chains - .5
    s = np.interp(v, joints, range(len(joints)))
    bones = len(joints) - 1
    for i in range(chains):
        gap = np.abs((c - i + chains / 2) % chains - chains / 2)
        for k in range(bones):
            lower = ramp(s, k - .3, k + .3) if k else 1.0
            upper = 1 - ramp(s, k + .7, k + 1.3) if k < bones - 1 else 1.0
            w[:, skel.index[f"cloak_{name}_{i}_{k + 1}"]] += (1 - held) * np.clip(1 - gap, 0, 1) * lower * upper
    part.weights = w / w.sum(1, keepdims=True)
    model.add(part)
    return sheet


def bodice(torso, grow, sleeve_end, flare=0.0, neck=.092, low=1.030, bust=.044, arm=.043, gather=.0030):
    """The upper half of a dress: close at the waist, sleeves that end at `sleeve_end` on the arm.

    neck: width of the opening, 0 for none. gather: depth of the small folds on the shoulders.
    """
    s = Sculpt()
    s.add(human.limb_loft(torso, grow, power=2.1), 0)
    if bust:
        s.add(ellipsoid((.060, 1.316, .054), (.052 + grow, .054, bust + grow)), .055, True)
    s.add(capsule((.046, 1.447, -.056), (.170, 1.439, -.065), arm + grow, arm + .003 + grow), .05, True)
    s.add(human.trapezius(grow, clothed=True), .035, True)
    span = sleeve_end - .165
    s.add(loft([(.165, 1.440, -.065), (.165 + span * .5, 1.440, -.068), (sleeve_end, 1.428, -.072)], [arm + .004 + grow, arm + .004 + grow + flare * .4, arm - .001 + grow + flare],
               [arm + .003 + grow, arm + .003 + grow, arm - .001 + grow], [arm + .005 + grow, arm + .009 + grow + flare * .5, arm + .003 + grow + flare * 1.3], up=UP), .04, True)
    s.keep(half_space((0, low, 0), (0, -1, 0)), .004)
    if neck:
        s.cut(ellipsoid((0, 1.530, .022), (neck, .075, .085)), .008)
    s.displace(lambda p: .0035 * fbm(p * (1, 1.8, 1), .055, 2, seed=8) + gather * np.sin((p[..., 1] * .55 + np.abs(p[..., 0])) / .030 * 2 * np.pi)
               * ramp(np.abs(p[..., 0]), .10, .17) * (1 - ramp(np.abs(p[..., 0]), .22, .30)))
    return s


def mantle(model, skel, length=.98, around=332, scale=(1.0, 1.0), node="", paint="wool", collar=.024, frames=70, cells=(31, 18)):
    """A cloak round both shoulders, open in front, on the bones cloak_a_1 to cloak_e_4.

    scale: width and depth of the shoulders it falls over, relative to a woman's.
    """
    k, d = scale
    bust = Sculpt()
    bust.add(loft([(0, 1.56, -.03), (0, 1.505, -.045), (0, 1.44, -.045), (0, 1.25, -.03), (0, 1.05, -.02), (0, .80, -.01), (0, .10, -.01)],
                  np.array([.070, .165, .275, .325, .345, .350, .365]) * k, np.array([.060, .085, .125, .145, .160, .190, .220]) * d,
                  np.array([.075, .105, .135, .145, .165, .200, .230]) * d, up=(0, 0, 1), power=2.3, samples=36))
    body = reduce(*bust.mesh(.016), 2600)
    nu, nv = 72, 40
    u, t = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij")
    neck = catmull(np.array([(-.022, 1.492, .058), (-.080, 1.515, .010), (-.082, 1.530, -.060), (0, 1.538, -.105), (.082, 1.530, -.060), (.080, 1.515, .010), (.022, 1.492, .058)])
                   * (k, 1, d), 120)
    at = lambda x: np.stack([np.interp(x, np.linspace(0, 1, len(neck)), neck[:, a]) for a in range(3)], -1)
    angle = np.radians(-(360 - around) / 2 - around * u)
    out = np.stack([np.sin(angle) * .85, np.full_like(u, .20), np.cos(angle) * .85], -1)
    start = at(u) + out * (length * t)[..., None]
    pinned = np.zeros((nu, nv), bool)
    pinned[:, 0] = True
    sheet = Drape(drape(start, pinned, [body, GROUND], frames=frames, mass=.7, stiffness=22, bend=3.0, friction=2), .8)
    for c, at_u in enumerate(wanderer.CHAINS):
        points = sheet.at(np.full(5, at_u), np.array(wanderer.JOINTS))
        for j in range(4):
            skel.add(f"cloak_{'abcde'[c]}_{j + 1}", "spine_top" if j == 0 else f"cloak_{'abcde'[c]}_{j}", points[j], points[j + 1] - points[j],
                     (0, 0, -1) if abs(points[j][0]) > .02 else (1, 0, 0))
    part = sheet.sheet("cloak", *cells, .006, paint, material="cloak", node=node, flip=wanderer.outward(sheet))
    w = part.weights = wanderer.cloak_weights(skel, part.st[:, 0], part.st[:, 1])
    w[:, skel.index["spine_top"]] += w[:, skel.index["clavicle_l"]]
    w[:, skel.index["clavicle_l"]] = 0
    part.data["size"] = (2.2 * k, length)
    model.add(part)
    if collar:
        thick = np.array([.58, .80, .92, .96, 1, 1, 1, .96, .92, .80, .58]) * collar
        roll = Sculpt().add(tube(neck[::12], thick, samples=30), 0).displace(lambda p: .33 * collar * fbm(p * (1, 1.6, 1), .040, 2, seed=5))
        ring = sculpt_part("collar", roll, skel, paint, 560, .005, bones={"spine_top": 1}, material="cloak", node=node)
        ring.st = np.stack([ring.verts[:, 0] * 2, ring.verts[:, 1] * 2, np.full(len(ring.verts), 3.0)], 1)
        model.add(ring)
    return sheet
