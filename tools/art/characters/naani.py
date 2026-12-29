"""Naani of the Lesser Redoubt: a torn grey-white travelling dress over close dark layers.

The mesh `naani_cloak` is his cloak, for when she wears it; hide it until then.
"""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.model import Model, borrow_weights, Tube, plate
from lib.noise import fbm, smoothstep
from lib.paint import cloth, leather, mix
from lib.sdf import Sculpt, box, ellipsoid, loft

from . import face, face_rig, garments, wanderer, woman
from .human import ramp, sculpt_part
from .woman import proportions  # noqa: F401  used by the pipeline

UP = (0, 1, 0)
SKIRT = dict(chains=8, joints=(.20, .48, .75, 1.0))
TEARS = ((.13, .20), (.31, .10), (.47, .30), (.66, .13), (.79, .24), (.92, .08))      # where round the hem, how deep


def boot_sculpt():
    """Soft boots, bound with cloth."""
    s = Sculpt()
    s.add(loft([(.090, .340, -.016), (.090, .240, -.030), (.089, .130, -.046), (.089, .080, -.050)], [.055, .049, .042, .044], [.050, .047, .047, .052], [.066, .054, .046, .050],
               up=(0, 0, 1), samples=16), 0)
    s.add(ellipsoid((.089, .050, -.060), (.041, .050, .046)), .03)
    s.add(loft([(.089, .080, -.04), (.090, .062, .03), (.091, .042, .10), (.092, .028, .165), (.092, .022, .200)], [.040, .043, .045, .038, .020], [.044, .038, .026, .017, .009],
               [.07, .055, .040, .026, .018], up=UP, samples=20), .03)
    s.add(loft([(.089, .008, -.098), (.090, .008, .05), (.092, .008, .200)], [.036, .044, .026], [.009, .009, .008], up=UP, power=4, samples=8), .004)
    s.keep(((lambda p: -p[..., 1]), np.full(3, -9.0), np.full(3, 9.0)), .003)
    return s.displace(lambda p: .0026 * binding(p) + .0015 * fbm(p, .03, 2, seed=3))


def binding(p):
    """Crossed bandage: 0 at the edges of each turn, 1 in its middle."""
    a = np.arctan2(p[..., 0] - .090, p[..., 2] + .03) / (2 * np.pi)
    turn = (p[..., 1] / .042 + a) % 1
    return ramp(p[..., 1], .095, .105) * np.clip(np.sin(np.pi * turn), 0, 1) ** .35


def build(skel):
    model = Model("naani", skel)
    body = woman.person(model, skel, "wraps", .425)
    form, flow = woman.hair_cap()
    hair = sculpt_part("hair", form, skel, "hair", 3000, .0032, bones="head", density=1.9, bounds=(np.array([-.12, 1.555, -.165]), np.array([.12, 1.86, .085])))
    hair.data["flow"] = flow
    model.add(hair)
    model.add(woman.wisps(skel))
    top = garments.bodice(woman.TORSO, .013, .455, .020)
    bodice = sculpt_part("bodice", top, skel, "linen", 2300, .005, bones="spine_top", material="cloth", bounds=(np.array([-.50, 1.02, -.24]), np.array([.50, 1.53, .16])))
    bodice.weights = borrow_weights(bodice.verts, bodice.faces, body)
    model.add(bodice)

    def hem(u):
        cut = sum(deep * np.clip(1 - np.abs(u - at) / .013, 0, 1) for at, deep in TEARS)
        return 1 - cut * 1.6 - .05 * (fbm(np.stack([u * 26, 0 * u, 0 * u], -1), 1.0, 3, seed=4) + .5)

    columns = np.concatenate([[at - .012, at, at + .012] for at, _ in TEARS])
    garments.skirt(model, skel, "skirt", top=1.062, length=.70, hem_radius=.34, paint="linen", pleats=13, hem=hem, columns=columns, **SKIRT)

    waist = Tube([(0, 1.020, -.004), (0, 1.052, -.003), (0, 1.086, -.002)], [.150, .142, .136], [.098, .094, .092], [.102, .096, .092], (0, 0, 1), 2.1)
    model.add(plate("sash", lambda th, t: waist(th, t, .003 * np.sin(t * 9 + np.radians(th) * 2)), (-180, 180), (0, 1), 22, 6, .005, paint="sash", closed=True, lip=.008,
                    bones={"pelvis": .6, "spine_01": .4}, inside=(0, 1.05, 0)))
    pouch = Sculpt().add(box((.150, .985, .046), (.040, .050, .026), quat.euler(y=52), .020))
    pouch.add(box((.152, 1.005, .049), (.043, .032, .026), quat.euler(y=52), .018), .003).displace(lambda p: .003 * fbm(p, .04, 2))
    model.add(sculpt_part("pouch", pouch, skel, "hide", 360, .005, bones={"pelvis": .7, "thigh_l": .3}))
    boot = sculpt_part("boot_l", boot_sculpt(), skel, "boot", 760, .0045, weight_radii={"calf_l": .06, "foot_l": .05, "ball_l": .05}, smooth=4)
    model.add(boot)
    model.add_mirrored(boot)
    # His cloak, too long for her, held shut at the throat.
    garments.mantle(model, skel, node="cloak")
    return model


# -- surfaces ---------------------------------------------------------------

def linen(s):
    """Grey-white cloth that has crossed the Night Land: thin, scorched, stained from the hem upwards."""
    p = s.p
    if s.name == "skirt":
        size = s.part.data["size"]
        keep, s.st = s.st, np.stack([s.st[:, 0] * size[0], s.st[:, 1] * size[1]], 1)
        cloth(s, (.250, .243, .228), weave=.0016, seed=51, coarse=1.1, faded=(.34, .335, .32))
        s.st = keep
        down = keep[:, 1]
    else:
        cloth(s, (.250, .243, .228), weave=.0016, seed=51, coarse=1.1, faded=(.34, .335, .32))
        down = .20 + np.clip((1.45 - p[:, 1]) * .7, 0, .3) + .5 * smoothstep(.40, .47, np.abs(p[:, 0]))
    dirt = smoothstep(.30, 1.0, down + .28 * fbm(p, .10, 4, seed=5) + .10 * fbm(p, .02, 2, seed=6))
    s.color = mix(s.color, (.062, .052, .044), .86 * dirt)
    burnt = smoothstep(.42, .60, fbm(p, .085, 3, seed=15) + .25 * dirt)
    s.color = mix(s.color, (.018, .015, .013), .75 * burnt)
    # Mended once, by someone in a hurry.
    seam = np.abs(((p[:, 0] * .8 + p[:, 1] * .6) / .27) % 1 - .5) * .27
    stitch = (seam < .0011) & (np.sin((p[:, 1] - p[:, 0]) / .0016) > .1) & (fbm(p, .2, 2, seed=25) > .05)
    s.color = mix(s.color, (.05, .045, .04), stitch * .8)
    s.height += .0008 * np.exp(-(seam / .002) ** 2) * (fbm(p, .2, 2, seed=25) > .05)


def wraps(s):
    """The close dark layer; on forearms and shins it is bound with strips."""
    cloth(s, (.034, .034, .039), weave=.0013, seed=61, coarse=.8, faded=(.075, .073, .072))
    p = s.p
    arm = smoothstep(.50, .52, np.abs(p[:, 0]))
    a = np.arctan2(p[:, 1] - 1.443, p[:, 2] + .070) / (2 * np.pi)
    turn = (np.abs(p[:, 0]) / .030 + a) % 1
    ridge = np.clip(np.sin(np.pi * turn), 0, 1) ** .4
    s.height += .0024 * ridge * arm
    s.color = mix(s.color, np.array((.120, .110, .098)) * (.45 + .55 * ridge)[:, None] * (1 + .4 * fbm(p, .03, 3, seed=9))[:, None], arm)


def boot(s):
    cloth(s, (.095, .085, .072), weave=.0018, seed=71, coarse=1.0, faded=(.16, .145, .125))
    b = binding(s.p)
    foot = smoothstep(.115, .095, s.p[:, 1])
    s.color *= (.50 + .50 * np.maximum(b, foot))[:, None]
    keep = s.height.copy(), s.color.copy(), s.rough.copy()
    leather(s, (.050, .037, .028), seed=72)
    for name, old in zip(("height", "color", "rough"), keep):
        setattr(s, name, mix(old, getattr(s, name), foot))
    mud = smoothstep(.12, .0, s.p[:, 1] + .03 * fbm(s.p, .03, 3))
    s.color = mix(s.color, (.040, .034, .030), .8 * mud)


def sash(s):
    cloth(s, (.075, .030, .024), weave=.0020, seed=81, coarse=1.6, faded=(.15, .075, .058))
    s.height += .0016 * np.sin(s.st[:, 1] / .0042 + 2 * fbm(s.p, .05, 2))


def hide(s):
    leather(s, (.085, .058, .040), seed=91)


SHADERS = {"skin": face.skin_shader(woman.LOOK), "mouth": face_rig.mouth_shader(woman.LOOK), "eye": face.eye_shader(woman.LOOK), "hair": face.hair_shader(woman.LOOK.hair), "linen": linen, "wraps": wraps, "boot": boot,
           "sash": sash, "hide": hide, "wool": wanderer.wool}
MATERIALS = {"main": dict(metallic=0.0), "cloth": dict(metallic=0.0, double_sided=True), "cloak": dict(metallic=0.0)}


def bake_pose(model):
    return wanderer.bake_pose(model)


def motion(model, m2m):
    from . import naani_motion

    return naani_motion.make(model, m2m)
