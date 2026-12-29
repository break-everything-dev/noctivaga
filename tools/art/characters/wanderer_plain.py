"""The Wanderer at home: shirt, tunic, trousers, soft boots, his own face. Same bones and clips, without the Diskos."""

from __future__ import annotations

import numpy as np

from lib.model import Model, Tube, plate
from lib.noise import fbm, smoothstep
from lib.paint import cloth, leather, mix
from lib.sdf import Sculpt, half_space, loft
from lib.unwrap import patch

from . import face, face_rig, garments, human, naani, wanderer
from .human import ramp, sculpt_part

LOOK = face.WANDERER

HEM = .705


def build(skel):
    model = Model("wanderer_plain", skel)
    skel.add("carry", "spine_top", (.20, 1.05, .22), (0, 1, 0), (0, 0, 1))
    face_rig.add_bones(skel, LOOK)
    form = human.body_sculpt(slim=.004, feet=False)
    legs = sculpt_part("trousers", form, skel, "trousers", 3000, .007, weight_radii=human.radii(), density=.8)
    keep = (legs.verts[:, 1] < .800)[legs.faces].all(1)
    used, faces = np.unique(legs.faces[keep], return_inverse=True)
    legs.verts, legs.weights, legs.faces = legs.verts[used], legs.weights[used], faces.reshape(-1, 3)
    model.add(legs)
    # Shirt: loose sleeves to the wrist, an open collar; over it a close sleeveless tunic.
    shirt = garments.bodice(human.TORSO, .002, .735, .012, neck=.070, low=.99, bust=0, arm=.046, gather=.0012)
    model.add(sculpt_part("shirt", shirt, skel, "shirt", 2600, .006, weight_radii=human.radii(), material="cloth", smooth=8, bounds=(np.array([-.80, .98, -.26]), np.array([.80, 1.56, .18]))))
    model.add(tunic_part(skel))
    belt = Tube([(0, .985, -.008), (0, 1.005, -.008), (0, 1.028, -.007)], [.171, .166, .158], [.118, .115, .112], [.128, .123, .117], (0, 0, 1), 2.2)
    model.add(plate("belt", lambda th, t: belt(th, t), (-180, 180), (0, 1), 20, 5, .005, paint="leather", closed=True, lip=.006, bones={"pelvis": .8, "spine_01": .2}, inside=(0, 1.0, 0)))
    hand = sculpt_part("hand_l", human.hand_sculpt(skel, .98), skel, "skin", 1000, .003, weight_radii=human.radii(True), smooth=3, density=1.2)
    boot = sculpt_part("boot_l", naani.boot_sculpt(), skel, "boot", 760, .0045, weight_radii={"calf_l": .06, "foot_l": .05, "ball_l": .05}, smooth=4)
    boot.verts = (boot.verts - (.089, 0, -.05)) * (1.12, 1.0, 1.10) + (.089, 0, -.05)
    boot.form = None
    for part in (hand, boot):
        model.add(part)
        model.add_mirrored(part)
    face_rig.add_head(model, skel, LOOK)
    model.add(sculpt_part("hair", face.short_hair(seed=5, count=230), skel, "hair", 2600, .0032, bones="head", density=1.9, bounds=(np.array([-.13, 1.62, -.15]), np.array([.13, 1.90, .12]))))
    return model


def tunic_sculpt():
    """Close at the chest, girt at the waist, and falling in soft folds to the middle of the thigh: one closed form."""
    levels = np.array([(0, .660, -.012), (0, .760, -.010), (0, .870, -.008), (0, .985, -.008), (0, 1.060, -.004)])
    across, front, back = np.array([.224, .212, .190, .158, .142]), np.array([.166, .156, .134, .106, .096]), np.array([.178, .168, .146, .116, .100])

    def folds(p):
        th = np.arctan2(p[..., 0] / .20, (p[..., 2] + .008) / .15)
        return .009 * ramp(p[..., 1], .99, .74) * (np.sin(th * 11 + .6 * np.sin(th * 3)) + .5 * np.sin(th * 5 + 1.3 - 6 * p[..., 1]))

    def fall(thinner):
        return Sculpt().add(loft(levels, across - thinner, front - thinner, back - thinner, power=2.2), 0)

    skirt = fall(0)
    skirt.displace(folds)
    # Hollow only as far up as anybody can look.
    inside = fall(.010).keep(half_space((0, .790, 0), (0, 1, 0)), .02)
    inside.displace(folds)
    skirt.carve(inside)
    skirt.keep(half_space((0, HEM, 0), (0, -1, 0)), .002)
    s = garments.bodice(human.TORSO, .013, .205, 0, neck=.102, low=.96, bust=0, arm=.049, gather=0)
    return s.merge(skirt, .014)


def tunic_part(skel):
    part = sculpt_part("tunic", tunic_sculpt(), skel, "tunic", 3600, .005, weight_radii=human.radii(), material="cloth", smooth=8,
                       bounds=(np.array([-.27, .68, -.26]), np.array([.27, 1.56, .20])))
    # Below the belt it goes with the thighs, shared softly between them.
    y, x = part.verts[:, 1], part.verts[:, 0]
    leg, near, below = .88 * ramp(y, .97, .75), ramp(x, -.09, .09), ramp(y, 1.03, .96)
    w = np.zeros((len(y), len(skel.names)))
    w[:, skel.index["thigh_l"]], w[:, skel.index["thigh_r"]], w[:, skel.index["pelvis"]] = leg * near, leg * (1 - near), 1 - leg
    dense = np.zeros_like(w)
    dense[:, :part.weights.shape[1]] = part.weights
    part.weights = dense * (1 - below)[:, None] + w * below[:, None]
    # Seams only at the sides, not across the chest and the back.
    corners = part.verts[part.faces]
    middle, normal = corners.mean(1), np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    outside = (np.abs(middle[:, 0]) < .185) & (middle[:, 1] < 1.475)
    part.data["whole"] = [patch(part.faces, outside & (sign * normal[:, 2] > 0) & (sign * (middle[:, 2] + .015) > 0)) for sign in (1, -1)]
    return part


# -- surfaces ---------------------------------------------------------------

def shirt(s):
    cloth(s, (.330, .310, .270), weave=.0013, seed=201, coarse=.9, faded=(.42, .40, .355))
    s.color *= (1 - .35 * s.cavity)[:, None]


def tunic(s):
    """Dark blue-grey wool, a plain stitched edge, a row of small horn buttons in front."""
    cloth(s, (.050, .058, .072), weave=.0020, seed=211, coarse=1.3, faded=(.10, .108, .122))
    x, y, front = s.p[:, 0], s.p[:, 1], s.p[:, 2] > 0
    around = np.arctan2(x, s.p[:, 2])
    stitch = (np.abs(y - HEM - .017) < .0012) & (np.sin(around * 170) > -.2)
    s.color = mix(s.color, (.22, .20, .16), stitch * .7)
    seam = np.exp(-((x - .012) / .0016) ** 2) * front
    s.height -= .0010 * seam
    s.color *= (1 - .5 * seam)[:, None]
    row = ((y - 1.06) / .052) % 1 - .5
    button = np.hypot(x + .002, row * .052) < .0068
    on = button & front & (y > 1.05) & (y < 1.42)
    s.height += .0016 * on
    s.color = mix(s.color, (.17, .125, .080), on * 1.0)


def trousers(s):
    cloth(s, (.070, .062, .054), weave=.0017, seed=221, coarse=1.1, faded=(.125, .112, .098))
    knee = np.exp(-((s.p[:, 1] - .53) / .06) ** 2) * (s.p[:, 2] > 0)
    s.color = mix(s.color, (.15, .135, .12), .35 * knee * (1 + fbm(s.p, .03, 2)))


def boot(s):
    leather(s, (.080, .054, .036), seed=231)
    lace = naani.binding(s.p)
    s.color *= (.72 + .28 * lace)[:, None]
    s.color = mix(s.color, (.045, .033, .025), smoothstep(.030, .012, s.p[:, 1]))


SHADERS = {"skin": face.skin_shader(LOOK), "mouth": face_rig.mouth_shader(LOOK), "eye": face.eye_shader(LOOK), "hair": face.hair_shader(LOOK.hair), "shirt": shirt, "tunic": tunic, "trousers": trousers, "boot": boot,
           "leather": wanderer.strap_leather}
MATERIALS = {"main": dict(metallic=0.0), "cloth": dict(metallic=0.0, double_sided=True)}


def proportions(p):
    """The Wanderer's build; without a gorget the neck shows, so it is a little shorter."""
    return wanderer.proportions(p - ramp(p[..., 1], 1.465, 1.605)[..., None] * (0, .022, 0))


def bake_pose(model):
    return wanderer.bake_pose(model)


def motion(model, m2m):
    from . import wanderer_motion

    moves = wanderer_motion.Moves(model.skel, m2m, cloak=False, skirts=False)
    moves.armed = False
    clips, speeds, windows = wanderer_motion.make(model, m2m, moves=moves)
    # He blinks; the armoured man's face is in the dark and never needed to.
    for name, clip in clips.items():
        t = np.arange(len(clip)) / 30
        shut = sum(np.exp(-(((t - at) / .06) ** 2)) for at in (1.1, 3.4) if at < clip.seconds)
        for side in "lr":
            clips[name] = clips[name].turn(f"eyelid_{side}", 47.0 * np.broadcast_to(shut, t.shape), space="local")
    return clips, speeds, windows


