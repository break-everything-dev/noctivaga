"""The Wanderer at home: shirt, tunic, trousers, soft boots, his own face. Same bones and clips, without the Diskos."""

from __future__ import annotations

import numpy as np

from lib.model import Model, Tube, plate
from lib.noise import fbm, smoothstep
from lib.paint import cloth, leather, mix

from . import face, garments, human, naani, wanderer
from .human import ramp, sculpt_part

LOOK = face.Look(jaw=.0040, chin=.0015, nose=.0018, brow=.0020, lips=.80, neck=.049, tired=.55, smile=.0004, skin=(.350, .228, .168), lip_colour=(.235, .118, .095),
                 hair=(.024, .017, .013), iris=(.075, .062, .040))


def build(skel):
    model = Model("wanderer_plain", skel)
    skel.add("carry", "spine_top", (.20, 1.05, .22), (0, 1, 0), (0, 0, 1))
    face.add_eyelids(skel)
    form = human.body_sculpt(slim=.004, feet=False)
    legs = sculpt_part("trousers", form, skel, "trousers", 3000, .007, weight_radii=human.radii(), density=.8)
    keep = (legs.verts[:, 1] < 1.06)[legs.faces].all(1)
    used, faces = np.unique(legs.faces[keep], return_inverse=True)
    legs.verts, legs.weights, legs.faces = legs.verts[used], legs.weights[used], faces.reshape(-1, 3)
    model.add(legs)
    # Shirt: loose sleeves to the wrist, an open collar; over it a close sleeveless tunic.
    shirt = garments.bodice(human.TORSO, .002, .735, .012, neck=.070, low=.99, bust=0, arm=.050)
    model.add(sculpt_part("shirt", shirt, skel, "shirt", 2600, .006, weight_radii=human.radii(), material="cloth", smooth=8, bounds=(np.array([-.80, .98, -.26]), np.array([.80, 1.56, .18]))))
    tunic = garments.bodice(human.TORSO, .015, .215, .0, neck=.104, low=.985, bust=0, arm=.052)

    model.add(sculpt_part("tunic", tunic, skel, "tunic", 1900, .006, weight_radii=human.radii(), material="cloth", smooth=8, bounds=(np.array([-.27, .97, -.26]), np.array([.27, 1.56, .18]))))
    human.skirt(model, skel, hem=.700, paint="tunic", scale=1.02, chains=False)
    belt = Tube([(0, .985, -.008), (0, 1.005, -.008), (0, 1.028, -.007)], [.160, .155, .150], [.106, .105, .104], [.118, .114, .110], (0, 0, 1), 2.2)
    model.add(plate("belt", lambda th, t: belt(th, t), (-180, 180), (0, 1), 20, 5, .005, paint="leather", closed=True, lip=.006, bones={"pelvis": .8, "spine_01": .2}, inside=(0, 1.0, 0)))
    hand = sculpt_part("hand_l", human.hand_sculpt(skel, .98), skel, "skin", 1000, .003, weight_radii=human.radii(True), smooth=3, density=1.2)
    boot = sculpt_part("boot_l", naani.boot_sculpt(), skel, "boot", 760, .0045, weight_radii={"calf_l": .06, "foot_l": .05, "ball_l": .05}, smooth=4)
    boot.verts = (boot.verts - (.089, 0, -.05)) * (1.12, 1.0, 1.10) + (.089, 0, -.05)
    boot.form = None
    for part in (hand, boot):
        model.add(part)
        model.add_mirrored(part)
    head(model, skel, LOOK)
    model.add(sculpt_part("hair", face.short_hair(seed=5, count=230), skel, "hair", 2600, .0032, bones="head", density=1.9, bounds=(np.array([-.13, 1.62, -.15]), np.array([.13, 1.90, .12]))))
    return model


def head(model, skel, look, triangles=3400, density=3.6):
    """Head, neck, eyes and lids of anyone but the women."""
    part = sculpt_part("head", face.head_sculpt(look), skel, "skin", triangles, .0028, weight_radii={"head": .10, "neck_01": .05, "spine_top": .10}, smooth=8, density=density,
                       bounds=(np.array([-.13, 1.455, -.14]), np.array([.13, 1.845, .12])))
    over = part.verts[:, 1] > 1.59
    part.weights[over] = 0
    part.weights[over, skel.index["head"]] = 1
    model.add(part)
    for eye in face.eyes(skel):
        model.add(eye)
        model.add_mirrored(eye)


# -- surfaces ---------------------------------------------------------------

def shirt(s):
    cloth(s, (.330, .310, .270), weave=.0013, seed=201, coarse=.9, faded=(.42, .40, .355))
    s.color *= (1 - .35 * s.cavity)[:, None]


def tunic(s):
    """Dark blue-grey wool, a plain stitched edge, a row of small horn buttons in front."""
    cloth(s, (.050, .058, .072), weave=.0020, seed=211, coarse=1.3, faded=(.10, .108, .122))
    if s.name != "tunic":
        up = s.st[:, 1]
        line = (np.abs(up - .016) < .0012) & (np.sin(s.st[:, 0] / .0012) > -.2) & (s.st[:, 0] >= 0)
        s.color = mix(s.color, (.22, .20, .16), line * .7)
        return
    x, y, front = s.p[:, 0], s.p[:, 1], s.p[:, 2] > 0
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


SHADERS = {"skin": face.skin_shader(LOOK), "eye": face.eye_shader(LOOK), "hair": face.hair_shader(LOOK.hair), "shirt": shirt, "tunic": tunic, "trousers": trousers, "boot": boot,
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


