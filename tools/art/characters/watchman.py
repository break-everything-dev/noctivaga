"""A man-at-arms of the Redoubt: the Wanderer's armour without his history. No cloak, a shut helm, taller."""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.model import Model, Tube, plate
from lib.paint import mix
from lib.sdf import Sculpt, box, ellipsoid, half_space, loft, tube

from . import human, wanderer
from .human import sculpt_part


def helm_sculpt():
    """Closed: a plain pitched crown and a face-plate with one tall slit."""
    s = Sculpt()
    s.add(loft([(0, 1.590, .016), (0, 1.650, .010), (0, 1.710, .002), (0, 1.768, -.005), (0, 1.820, -.014), (0, 1.856, -.022)],
               [.072, .085, .0925, .085, .062, .034], [.086, .104, .110, .101, .073, .036], [.074, .094, .106, .104, .082, .044], up=(0, 0, 1), power=2.2, samples=20), 0)
    for side in (-1, 1):
        s.keep(half_space((0, 1.880, 0), (side * .74, .67, 0)), .030)
        s.keep(half_space((0, 1.70, .121), (side * .50, .02, .86)), .012)
    s.add(tube([(0, 1.745, .112), (0, 1.815, .076), (0, 1.858, .012), (0, 1.846, -.062), (0, 1.775, -.110)], [.007, .011, .013, .012, .007], flat=(1, .34), up=(1, 0, 0), samples=24), .007)
    s.add(tube([(0, 1.747, .118), (.042, 1.745, .104), (.078, 1.739, .064), (.095, 1.732, .008)], [.0065, .0065, .006, .003], samples=20), .005, True)
    for y, out, high in ((1.632, .002, .028), (1.600, .011, .028)):
        s.add(loft([(0, y + high, -.026), (0, y, -.031 - out * .5), (0, y - .006, -.032 - out * .55)], [.082, .088 + out, .090 + out], [.02] * 3, [.079, .087 + out, .089 + out],
                   up=(0, 0, 1), power=2.2, samples=9), .002)
    s.cut(box((0, 1.688, .110), (.0065, .044, .040), round_=.005), .002)                                              # the slit
    s.cut(box((.034, 1.716, .085), (.021, .0050, .050), quat.euler(y=26), .004), .002, True)                          # sights
    for k in range(4):
        s.cut(ellipsoid((.030, 1.646 - .011 * k, .100), (.0085, .0026, .03)), .0015, True)                            # breaths
    s.cut(ellipsoid((0, 1.560, -.004), (.066, .034, .068)), .006)
    return s


def build(skel, helm=True, name="watchman"):
    model = Model(name, skel)
    suit = sculpt_part("suit", human.body_sculpt(feet=False), skel, "quilt", 3600, .007, weight_radii=human.radii(), density=.6)
    wanderer.hide_covered(suit)
    model.add(suit)
    glove = sculpt_part("glove_l", human.hand_sculpt(skel, 1.10, plated=True), skel, "glove", 1000, .003, weight_radii=human.radii(True), smooth=3)
    glove.data["bones"] = (skel.rest_global()[1], skel)
    boot = sculpt_part("boot_l", human.boot_sculpt(), skel, "boot", 760, .004, weight_radii={"calf_l": .05, "foot_l": .05, "ball_l": .05}, smooth=4)
    for part in (glove, boot):
        model.add(part)
        model.add_mirrored(part)
    human.torso_armour(model)
    human.skirt(model, skel, hem=.52, paint="quilt")
    human.arm_armour(model, haute=None)
    human.leg_armour(model)
    if helm:
        model.add(sculpt_part("helm", helm_sculpt(), skel, "steel", 2200, .003, bones="head", density=2.0))
    belt = Tube([(0, .975, -.008), (0, .990, -.008), (0, 1.005, -.007)], [.170, .168, .165], [.122, .121, .119], [.128, .127, .124], (0, 0, 1), 2.2)
    model.add(plate("belt", lambda th, t: belt(th, t), (-180, 180), (0, 1), 20, 5, .005, paint="leather", closed=True, lip=.006, bones={"pelvis": 1}, inside=(0, .99, 0)))
    return model


def steel(s):
    """The same metal, newer, kept in a rack: less wear, less soot."""
    wanderer.steel(s)
    s.color = mix(s.color, (.27, .28, .295), .30)
    s.rough = np.clip(s.rough - .05, .15, .95)


SHADERS = dict(wanderer.SHADERS, steel=steel)
MATERIALS = {"main": dict(emissive=wanderer.GLOW, strength=2.0)}


def proportions(p):
    return wanderer.proportions(p) * 1.014


def bake_pose(model):
    return wanderer.bake_pose(model)


def motion(model, m2m):
    from . import watchman_motion

    return watchman_motion.make(model, m2m)
