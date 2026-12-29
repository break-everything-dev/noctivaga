"""Mirdath, in the days of light: a long pale summer dress and her hair down."""

from __future__ import annotations

from dataclasses import replace

import numpy as np

from lib.model import Model, Tube, borrow_weights, plate
from lib.noise import cells, smoothstep
from lib.paint import cloth, mix
from lib.sdf import catmull, tube

from . import face, face_rig, garments, wanderer, woman
from .human import ramp, sculpt_part
from .woman import proportions  # noqa: F401  used by the pipeline

LOOK = replace(woman.LOOK, tired=0.0, smile=.0016, skin=(.435, .275, .190), lip_colour=(.33, .13, .105), hair=(.030, .019, .012))
CHEST = np.array([-.122, 1.390, -.170]), np.array([.122, 1.845, .130])
SKIRT = dict(chains=9, joints=(.16, .37, .58, .79, 1.0))
HAIR = [(-.058, -.030), (-.030, -.072), (.0, -.086), (.030, -.072), (.058, -.030)]        # where the falls of hair begin (x, z)


def hair_sculpt():
    """The same combed crown; below the nape it falls loose to the middle of the back."""
    s, crown = woman.hair_cap(knot=False)
    paths, rng = [], np.random.default_rng(4)
    for x, z in HAIR:
        for k in range(4):
            j = rng.normal(0, 1, 6)
            a = np.array([x + .004 * j[0], 1.715 - .012 * k, z - .012 - .004 * k])
            wide = 1 + .55 * abs(x) / .058
            pts = [a, (x * 1.12 * wide + .007 * j[1], 1.620, -.106 + .16 * abs(x) - .010 * k), (x * 1.20 * wide + .010 * j[2], 1.500, -.150 + .20 * abs(x) - .007 * k),
                   (x * 1.25 * wide + .012 * j[3], 1.380, -.172 + .12 * abs(x)), (x * 1.10 * wide + .015 * j[4], 1.250 - .02 * k, -.158 + .05 * abs(x)),
                   (x * .95 * wide + .018 * j[5], 1.140 - .035 * k, -.142)]
            s.add(tube(pts, [.021, .0265, .0275, .0255, .0190, .0035], samples=26, flat=(1.0, .50), up=(.2 * j[0], 0, 1)), .013)
            paths.append(catmull(pts, 40))
    falls = face.flow_field(paths)

    def flow(p):
        low = p[:, 1] < 1.665
        a, b = (np.where(low, x, y) for x, y in zip(falls(p), crown(p)))
        return a, b

    return s, flow


def build(skel):
    model = Model("mirdath", skel)
    # Throat and breast are one skin with the face, down to well below the neckline.
    chest = garments.bodice(woman.TORSO, .001, .250, neck=0, low=1.375, arm=.040, gather=0)
    body = woman.person(model, skel, "stocking", .345, LOOK, chest=chest, bounds=CHEST)
    for c, (x, z) in enumerate(HAIR):
        pts = [(x * 1.3, 1.560, -.128 + .18 * abs(x)), (x * 1.4, 1.430, -.165 + .16 * abs(x)), (x * 1.3, 1.290, -.166), (x * 1.0, 1.130, -.142)]
        for k in range(3):
            skel.add(f"cloak_hair_{c}_{k + 1}", "head" if k == 0 else f"cloak_hair_{c}_{k}", pts[k], np.subtract(pts[k + 1], pts[k]), (0, 0, -1))
    form, flow = hair_sculpt()
    hair = sculpt_part("hair", form, skel, "hair", 4600, .0040, bones="head", density=1.9, bounds=(np.array([-.17, 1.00, -.26]), np.array([.17, 1.86, .085])))
    hair.data["flow"] = flow
    y, x = hair.verts[:, 1], hair.verts[:, 0]
    w = np.zeros((len(y), len(skel.names)))
    loose = 1 - ramp(y, 1.545, 1.655)
    w[:, skel.index["head"]] = 1 - loose
    c = np.interp(x, [-.078, -.040, 0, .040, .078], range(5))
    s = np.interp(-y, [-1.560, -1.430, -1.290, -1.130], range(4))
    for i in range(5):
        for k in range(3):
            lower = ramp(s, k - .3, k + .3) if k else 1.0
            upper = 1 - ramp(s, k + .7, k + 1.3) if k < 2 else 1.0
            w[:, skel.index[f"cloak_hair_{i}_{k + 1}"]] = loose * np.clip(1 - np.abs(c - i), 0, 1) * lower * upper
    hair.weights = w / w.sum(1, keepdims=True)
    model.add(hair)
    model.add(woman.wisps(skel))
    top = garments.bodice(woman.TORSO, .010, .375, .016, neck=.108, bust=.038, arm=.040, gather=.0018)
    bodice = sculpt_part("bodice", top, skel, "muslin", 2300, .005, bones="spine_top", material="cloth", bounds=(np.array([-.46, 1.02, -.24]), np.array([.46, 1.53, .16])))
    bodice.weights = borrow_weights(bodice.verts, bodice.faces, body)
    model.add(bodice)
    garments.skirt(model, skel, "skirt", top=1.075, length=1.05, hem_radius=.50, paint="muslin", pleats=17, nv=56, frames=80, mass=.28, rows=26,
                hem=lambda u: 1 - .012 * (1 + np.sin(u * 2 * np.pi * 17)), **SKIRT)
    waist = Tube([(0, 1.040, -.004), (0, 1.065, -.003), (0, 1.094, -.002)], [.140, .133, .126], [.090, .087, .085], [.094, .088, .084], (0, 0, 1), 2.1)
    model.add(plate("ribbon", lambda th, t: waist(th, t), (-180, 180), (0, 1), 22, 5, .003, paint="ribbon", closed=True, lip=.006,
                    bones={"pelvis": .6, "spine_01": .4}, inside=(0, 1.05, 0)))
    return model


# -- surfaces ---------------------------------------------------------------

def muslin(s):
    """Fine pale cotton with a sprig pattern so small that it only shows close to."""
    if s.name == "skirt":
        size = s.part.data["size"]
        s.st = np.stack([s.st[:, 0] * size[0], s.st[:, 1] * size[1]], 1)
    cloth(s, (.56, .53, .455), weave=.0011, seed=101, coarse=.25, faded=(.66, .635, .56))
    q = np.stack([s.st[:, 0], s.st[:, 1], 0 * s.p[:, 0]], 1) if s.name == "skirt" else np.stack([s.p[:, 0] + s.p[:, 2], s.p[:, 1], 0 * s.p[:, 0]], 1)
    d, _, ident = cells(q, .034, 7, .5)
    sprig = smoothstep(.115, .085, d) * (ident > .25)
    s.color = mix(s.color, (.60, .43, .10), .60 * sprig)
    s.color = s.color * (1 - .25 * s.cavity)[:, None]
    s.rough[:] = .85
    # Thin cloth lets light through: no fold and no sleeve is ever black.
    s.ao = .45 + .55 * s.ao


def ribbon(s):
    cloth(s, (.42, .30, .095), weave=.0009, seed=111, coarse=.5, faded=(.55, .42, .17))
    s.rough[:] = .5


def stocking(s):
    """Fine pale stockings and sleeves; at the neckline it is her own skin."""
    skin = face.skin_shader(LOOK)
    skin(s)
    bare = smoothstep(1.33, 1.38, s.p[:, 1]) * smoothstep(.24, .20, np.abs(s.p[:, 0]))
    s.color = mix(np.tile((.40, .355, .30), (len(s.p), 1)), s.color, bare)
    s.rough = mix(np.full(len(s.p), .9), s.rough, bare)


SHADERS = {"skin": face.skin_shader(LOOK), "mouth": face_rig.mouth_shader(LOOK), "eye": face.eye_shader(LOOK), "hair": face.hair_shader(LOOK.hair), "muslin": muslin, "ribbon": ribbon, "stocking": stocking}
MATERIALS = {"main": dict(metallic=0.0), "cloth": dict(metallic=0.0, double_sided=True)}


def bake_pose(model):
    return wanderer.bake_pose(model)


def motion(model, m2m):
    from . import naani_motion

    return naani_motion.make_mirdath(model, m2m)
