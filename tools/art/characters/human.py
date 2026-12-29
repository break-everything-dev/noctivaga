"""Shared human anatomy: sculpted bodies, hands, heads, and the Redoubt's armour.

Measurements are metres on the Mesh2Motion rest pose (arms out, facing +Z, the
figure's left at +X). Everything is made for the left side and mirrored.
"""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.model import Part, Tube, auto_weights, plate
from lib.scene import apply_modifiers, from_object, to_object
from lib.sdf import Sculpt, box, capsule, ellipsoid, loft, tube

UP = (0, 1, 0)

# Limb paths and sections: (points, across, front/top, back/bottom).
TORSO = dict(
    points=[(0, .86, -.012), (0, .95, -.012), (0, 1.05, -.002), (0, 1.15, .002), (0, 1.25, -.004),
            (0, 1.35, -.022), (0, 1.43, -.04), (0, 1.50, -.045)],
    across=[.144, .150, .130, .120, .138, .156, .143, .068],
    front=[.078, .084, .082, .082, .098, .103, .082, .055],
    back=[.095, .104, .084, .076, .090, .106, .096, .060], up=(0, 0, 1))
UPPER_ARM = dict(points=[(.165, 1.446, -.065), (.25, 1.446, -.067), (.36, 1.445, -.070), (.475, 1.444, -.073)],
                 across=[.060, .058, .053, .047], front=[.060, .056, .050, .046], up=UP)
FOREARM = dict(points=[(.455, 1.444, -.073), (.54, 1.443, -.071), (.65, 1.441, -.069), (.755, 1.439, -.068)],
               across=[.046, .052, .043, .033], front=[.046, .050, .040, .028], up=UP)
THIGH = dict(points=[(.092, .93, .0), (.094, .80, .004), (.092, .66, .012), (.089, .52, .018)],
             across=[.088, .084, .072, .058], front=[.088, .086, .074, .058], back=[.090, .086, .074, .056], up=(0, 0, 1))
SHIN = dict(points=[(.089, .54, .018), (.090, .42, .004), (.089, .26, -.026), (.089, .08, -.048)],
            across=[.054, .064, .047, .037], front=[.054, .048, .042, .040], back=[.052, .086, .052, .040], up=(0, 0, 1))

BONE_RADII = {
    "pelvis": .15, "spine_01": .13, "spine_02": .13, "spine_top": .15, "neck_01": .06, "head": .10,
    "clavicle": .07, "upperarm": .055, "lowerarm": .048, "wrist": .04,
    "thigh": .088, "calf": .058, "foot": .045, "ball": .04,
}
FINGERS = ("index", "middle", "ring", "pinky")


def lower_head(p, by):
    """Shorten the neck: all above the chin comes down by so much, what lies below the collar bones stays.

    Used in the maps of space that give everybody his proportions, so bones, hair and clasps go with it.
    """
    return p - ramp(p[..., 1], 1.465, 1.605)[..., None] * (0, by, 0)


def trapezius(grow=0.0, clothed=False):
    """From the side of the neck down to the shoulder. Skin and clothes are both laid over it; cloth begins lower."""
    line = [(.020, 1.592, -.046), (.043, 1.528, -.054), (.084, 1.484, -.059), (.135, 1.458, -.062)]
    radii = np.array([.018, .027, .027, .020]) + grow
    if clothed:
        line, radii = [(.058, 1.504, -.057), *line[2:]], radii[1:]
    return tube(line, radii, samples=20)


def radii(fingers=False, extra=None):
    out = {}
    for name, r in BONE_RADII.items():
        if name in ("clavicle", "upperarm", "lowerarm", "wrist", "thigh", "calf", "foot", "ball"):
            out[name + "_l"] = out[name + "_r"] = r
        else:
            out[name] = r
    if fingers:
        for side in "lr":
            for f in FINGERS + ("thumb",):
                for k in (1, 2, 3):
                    out[f"{f}_0{k}_{side}"] = .012
    out.update(extra or {})
    return out


def grown(limb, by):
    """The same limb, thicker by `by` metres all round."""
    out = dict(limb)
    for key in ("across", "front", "back"):
        if key in out:
            out[key] = [r + by for r in out[key]]
    return out


def limb_tube(limb, by=0.0, **kw):
    spec = grown(limb, by)
    return Tube(spec["points"], spec["across"], spec["front"], spec.get("back"), spec["up"], **kw)


def limb_loft(limb, by=0.0, **kw):
    spec = grown(limb, by)
    return loft(spec["points"], spec["across"], spec["front"], spec.get("back"), spec["up"], **kw)


def body_sculpt(slim=0.0, feet=True):
    """The padded under-suit: one continuous form from neck to foot."""
    s = Sculpt()
    s.add(limb_loft(TORSO, -.004 - slim, power=2.3))
    s.add(ellipsoid((.075, .88, -.045), (.078, .085, .075)), .04, True)            # seat
    s.add(capsule((0, 1.44, -.052), (0, 1.60, .004), .060 - slim, .054 - slim), .03)
    s.add(capsule((.055, 1.435, -.060), (.185, 1.446, -.066), .056, .058 - slim), .05, True)
    s.add(ellipsoid((.070, 1.33, .030), (.070, .070, .040)), .04, True)            # chest
    s.add(limb_loft(UPPER_ARM, -slim), .04, True)
    s.add(limb_loft(FOREARM, -slim), .02, True)
    s.add(limb_loft(THIGH, -slim), .035, True)
    s.add(limb_loft(SHIN, -slim), .02, True)
    if feet:
        s.add(ellipsoid((.089, .055, -.055), (.040, .055, .048)), .02, True)       # heel
        s.add(loft([(.089, .075, -.03), (.090, .055, .05), (.091, .036, .12), (.092, .030, .185)],
                   [.037, .043, .046, .036], [.045, .040, .030, .022], up=UP), .02, True)
        s.keep(((lambda p: -p[..., 1]), np.full(3, -9.0), np.full(3, 9.0)), .004)
    return s


def hand_sculpt(skel, thick=1.0, side="l", plated=False):
    """A gloved hand built on the finger bones; +X side. plated: raised plates on the back of each joint."""
    rot, pos = skel.rest_global()
    at = lambda n: pos[skel.index[f"{n}_{side}"]]
    s = Sculpt()
    wrist = at("wrist")
    s.add(capsule(wrist + (-.03, 0, 0), wrist + (.03, 0, 0), .030, .029))
    s.add(box(wrist + (.062, -.003, .0), (.045, .0165, .043), round_=.016), .02)
    s.add(ellipsoid(wrist + (.045, -.012, .028), (.036, .018, .020)), .015)        # ball of the thumb
    for f, r in (("index", .0112), ("middle", .0116), ("ring", .0110), ("pinky", .0098)):
        a, b, c = at(f + "_01"), at(f + "_02"), at(f + "_03")
        tip = c + quat.rotate(rot[skel.index[f"{f}_03_{side}"]], np.array([0, .024, 0.]))
        r *= thick
        s.add(capsule(a - (.02, 0, 0), a, r * 1.1), .012)
        s.add(capsule(a, b, r * 1.08, r), .006)
        s.add(capsule(b, c, r, r * .95), .003)
        s.add(capsule(c, tip, r * .95, r * .84), .003)
    a, b, c = at("thumb_01"), at("thumb_02"), at("thumb_03")
    tip = c + quat.rotate(rot[skel.index[f"thumb_03_{side}"]], np.array([0, .028, 0.]))
    s.add(capsule(a, b, .0165 * thick, .0135 * thick), .014)
    s.add(capsule(b, c, .0135 * thick, .0125 * thick), .005)
    s.add(capsule(c, tip, .0125 * thick, .0108 * thick), .003)
    if plated:
        s.displace(lambda p: .0030 * finger_plates(p, pos, skel))
    return s


def finger_plates(p, pos, skel):
    """0..1 mask of the plates on the back of a gauntlet's fingers (left hand, rest pose)."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    out = np.zeros(x.shape)
    for f in FINGERS:
        joints = [pos[skel.index[f"{f}_0{k}_l"]] for k in (1, 2, 3)]
        mid = np.interp(x, [j[0] for j in joints], [j[2] for j in joints])
        near = np.abs(z - mid) < .0135
        ends = [j[0] for j in joints] + [joints[2][0] + .032]
        for a, b in zip(ends[:-1], ends[1:]):
            out = np.maximum(out, near * ramp(x, a + .001, a + .003) * (1 - ramp(x, b - .003, b - .001)))
    a, b = pos[skel.index["thumb_02_l"]], pos[skel.index["thumb_03_l"]]
    for start, end in ((pos[skel.index["thumb_01_l"]], a), (a, b), (b, b + (b - a) * .8)):
        axis = end - start
        t = ((p - start) @ axis) / (axis @ axis)
        off = np.linalg.norm(p - start - t[..., None] * axis, axis=-1)
        out = np.maximum(out, (off < .022) * ramp(t, .06, .14) * (1 - ramp(t, .86, .94)) * (y > start[1] + t * axis[1]) * (z > -.045))
        y = p[..., 1]
    return out * ramp(p[..., 1], 1.434, 1.440)


def sculpt_part(name, sculpt, skel, paint, triangles, voxel=.006, bones=None, weight_radii=None, bounds=None,
                smooth=6, tips=None, **kwargs):
    """Mesh a sculpture, reduce it to a triangle count and skin it."""
    v, f = sculpt.mesh(voxel, bounds=bounds)
    v, f = reduce(v, f, triangles)
    v = sculpt.project(v, 1, voxel)
    part = Part(name, v, f, paint, form=sculpt, bones=bones, **kwargs)
    if bones is None:
        part.weights = auto_weights(v, f, skel, weight_radii or radii(), tips, smooth=smooth)
    return part


def reduce(v, f, triangles, symmetric=False):
    """Blender's collapse decimation; also drops stray specks."""
    obj = to_object("reduce", v, f)
    mod = obj.modifiers.new("d", "DECIMATE")
    mod.ratio = min(1.0, triangles / max(len(f), 1))
    mod.use_collapse_triangulate = True
    mod.use_symmetry = symmetric
    apply_modifiers(obj)
    v2, f2 = from_object(obj, evaluated=False)
    import bpy

    bpy.data.objects.remove(obj)
    f2 = np.array([[q[0], q[k], q[k + 1]] for q in f2 for k in range(1, len(q) - 1)])
    return np.asarray(v2, float), f2


def ramp(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# -- armour ---------------------------------------------------------------
#
# The Redoubt's people live inside a pyramid, so their armour repeats it: every
# plate is a pair of planes meeting in a ridge, and the light that shows a man's
# vigour comes through rows of small slits like the embrasures of their cities.

def height_to_t(tube, axis, value):
    """Parameter along a tube where one coordinate of its path reaches `value`."""
    t = np.linspace(0, 1, 400)
    p = tube.frame(t)[0][:, axis]
    order = np.argsort(p)
    return float(np.interp(value, p[order], t[order]))


def ridge(theta, wide, high, at=0.0):
    """A folded edge: rises in a straight line to a crest."""
    d = np.abs((np.asarray(theta) - at + 180) % 360 - 180)
    return high * np.maximum(0, 1 - np.sqrt(d * d + 2.0) / wide)


def _pyramid(d, reach, power=1.22):
    """Distance to an almost flat-sided octahedron along unit directions d."""
    return np.sum(np.abs(d / np.asarray(reach)) ** power, -1) ** (-1 / power)


def torso_armour(model, bare=False):
    """Cuirass, belly lames, faulds and gorget."""
    tube = limb_tube(TORSO, .011, power=2.2, facets=(0, 50, 92, 134, 171, 189, 226, 268, 310))
    at = lambda y: height_to_t(tube, 1, y)
    mid = (0, 1.2, -.01)

    def breast(th, t):
        rise = ramp(t, at(1.08), at(1.27)) * (1 - .7 * ramp(t, at(1.37), at(1.45)))
        return tube(th, t, .006 + ridge(th, 50, .030) * rise)

    def breast_trim(u, v):
        side = np.abs(u - .5) * 2
        top = 1 - .31 * ramp(side, .50, 1.0) - .10 * (1 - ramp(side, .0, .40))
        low = -.16 * (1 - side) ** 1.2
        return u, low + v * (top - low)

    model.add(plate("breast", breast, (-88, 88), (at(1.115), at(1.455)), 9, 11, .007, trim=breast_trim,
                    creases=(-50, 0, 50), bones={"spine_top": .8, "spine_02": .2}, inside=mid))

    def back(th, t):
        off = np.abs((th + 360) % 360 - 180)
        # Shoulder-blade planes fold down to a recessed spine, where the slits are.
        blade = ridge(off, 37, .016, 46) * ramp(t, at(1.12), at(1.30))
        spine = -.007 * (1 - ramp(off, 8.0, 10.5))
        return tube(th, t, .008 + blade + spine)

    model.add(plate("back", back, (92, 268), (at(1.115), at(1.470)), 9, 11, .007, trim=lambda u, v: (
        u, v * (1 - .27 * ramp(np.abs(u - .5) * 2, .56, 1.0))),
        creases=(134, 171, 189, 226), bones={"spine_top": .8, "spine_02": .2}, inside=mid, density=1.5))

    for k, (lo, hi, lift, w) in enumerate(((1.075, 1.135, .003, {"spine_02": .6, "spine_01": .4}),
                                           (1.030, 1.095, .006, {"spine_01": .8, "spine_02": .2}),
                                           (.985, 1.050, .009, {"spine_01": .5, "pelvis": .5}))):
        model.add(plate(f"belly_{k}", lambda th, t, lift=lift: tube(th, t, lift + ridge(th, 50, .014)),
                        (-180, 180), (at(lo), at(hi)), 8, 6, .005, closed=True, lip=.008, creases=tube.folds(-180, 180), bones=w, inside=mid, density=.8))

    hip = Tube([(0, .78, -.012), (0, .90, -.012), (0, 1.01, -.006)], [.205, .182, .154], [.140, .118, .102], [.160, .138, .108], (0, 0, 1), 2.2, facets=(0, 45, 92, 138, 222, 268, 315))
    hat = lambda y: height_to_t(hip, 1, y)
    for k, (lo, hi, lift, leg) in enumerate(((.940, 1.010, .006, .10), (.885, .960, .013, .25), (.825, .905, .020, .45))):
        part = plate(f"fauld_{k}_l", lambda th, t, lift=lift: hip(th, t, lift + ridge(th, 42, .016, 92)), (30, 152), (hat(lo), hat(hi)), 7, 6, .005,
                     lip=.010, trim=lambda u, v: (u, v - .30 * (1 - v) * (1 - np.abs(u - .5) * 2)),
                     creases=hip.folds(30, 152), bones={"pelvis": 1 - leg, "thigh_l": leg}, inside=(0, .9, 0), density=.8)
        model.add(part)
        model.add_mirrored(part)

    neck = Tube([(0, 1.440, -.050), (0, 1.50, -.040), (0, 1.565, -.018)], [.118, .086, .080], [.096, .080, .080], [.104, .084, .080], (0, .3, 1), 2.0, facets=range(0, 360, 45))
    for k, (lo, hi, lift, w) in enumerate(((.0, .60, .004, {"spine_top": .8, "neck_01": .2}), (.42, 1.0, .0, {"neck_01": .75, "spine_top": .25}))):
        model.add(plate(f"gorget_{k}", lambda th, t, lift=lift: neck(th, t, lift + .008 * ramp(t, .75, 1.0) + ridge(th, 45, .014)), (-180, 180), (lo, hi), 8, 6, .005,
                        closed=True, lip=.008, creases=neck.folds(-180, 180), bones=w, inside=(0, 1.5, -.04), density=.8))


SKIRT_ANGLES = (18, 62, 112, 162)
SKIRT_JOINTS = (.30, .55, .78, 1.0)


def skirt(model, skel, hem=.40, flare=.0, paint="cloth", scale=1.0, chains=True):
    """A long quilted coat-skirt under the faulds, split front and back.

    Each half hangs on four chains of three bones, cloak_skirt_<side><chain>_<n>. scale: narrower for someone without armour.
    chains=False: a short one that simply goes with the thighs.
    """
    form = Tube([(0, hem, -.012), (0, .62, -.008), (0, .80, -.008), (0, .99, -.008)], *(np.array(r) * scale for r in ([.245 + flare, .214, .188, .138],
                [.190 + flare, .158, .132, .090], [.225 + flare, .182, .146, .098])), (0, 0, 1), 2.2)
    span = (4, 178)

    def fold(th, t):
        deep = np.clip(1 - t, 0, 1) ** 1.3
        return form(th, t, deep * (.014 * np.sin(np.radians(th) * 13) + .010 * np.sin(np.radians(th) * 7 + 1)))

    part = plate("skirt_l", fold, span, (0, 1), 27, 11, .005, paint=paint, lip=.02, inside=(0, .8, 0), density=.7,
                 trim=lambda u, v: (.5 + (u - .5) * (1 - .05 * (1 - v)), v + .03 * (1 - v) * np.sin(u * 9)))
    if not chains:
        y, x = part.verts[:, 1], part.verts[:, 0]
        leg, near = .88 * ramp(y, .96, .74), ramp(x, -.07, .07)
        w = np.zeros((len(y), len(skel.names)))
        w[:, skel.index["thigh_l"]], w[:, skel.index["thigh_r"]], w[:, skel.index["pelvis"]] = leg * near, leg * (1 - near), 1 - leg
        part.weights = w
        model.add(part)
        model.add_mirrored(part)
        return
    top, low = .99, hem
    down = np.clip((top - part.verts[:, 1]) / (top - low), 0, 1)
    around = np.degrees(np.arctan2(part.verts[:, 0] / .19, (part.verts[:, 2] + .008) / .15))
    for side, sign in (("l", 1), ("r", -1)):
        for c, angle in enumerate(SKIRT_ANGLES):
            points = [form(np.array(float(angle)), np.array(1 - d)) * (sign, 1, 1) for d in SKIRT_JOINTS]
            for k in range(3):
                name = f"cloak_skirt_{side}{c}_{k + 1}"
                skel.add(name, "pelvis" if k == 0 else f"cloak_skirt_{side}{c}_{k}", points[k], points[k + 1] - points[k], (0, 0, -1))
    w = np.zeros((len(down), len(skel.names)))
    held = 1 - ramp(down, SKIRT_JOINTS[0] - .10, SKIRT_JOINTS[0] + .10)
    w[:, skel.index["pelvis"]] = held
    c = np.interp(around, SKIRT_ANGLES, range(4))
    s = np.interp(down, SKIRT_JOINTS, range(4))
    for i in range(4):
        across = np.clip(1 - np.abs(c - i), 0, 1)
        for k in range(3):
            lower = ramp(s, k - .3, k + .3) if k else 1.0
            upper = 1 - ramp(s, k + .7, k + 1.3) if k < 2 else 1.0
            w[:, skel.index[f"cloak_skirt_l{i}_{k + 1}"]] = (1 - held) * across * lower * upper
    part.weights = w / w.sum(1, keepdims=True)
    model.add(part)
    model.add_mirrored(part)


def skirt_chains(skel, side):
    """(names, tips) for lib.secondary.Chains."""
    names = [[f"cloak_skirt_{side}{c}_{k}" for k in (1, 2, 3)] for c in range(4)]
    rot, pos = skel.rest_global()
    tips = []
    for chain in names:
        a, b = pos[skel.index[chain[1]]], pos[skel.index[chain[2]]]
        tips.append(b + (b - a) * (SKIRT_JOINTS[3] - SKIRT_JOINTS[2]) / (SKIRT_JOINTS[2] - SKIRT_JOINTS[1]))
    return names, tips


def shoulder_roof():
    """Pauldron form: a pitched roof over the joint, opening down the arm."""
    tube = Tube([(.088, 1.470, -.066), (.160, 1.462, -.066), (.245, 1.448, -.067), (.345, 1.445, -.069)],
                [.082, .104, .092, .070], [.060, .102, .094, .068], None, UP, 1.9, facets=(0, 58, 112, 180, 248, 302))
    return lambda th, t, lift=0.0: tube(th, t, lift + ridge(th, 58, .012))


def arm_armour(model, haute="r"):
    parts = []
    roof = shoulder_roof()
    mid = (.2, 1.42, -.066)
    lames = ((.00, .50, .015, {"clavicle_l": .55, "upperarm_l": .45}, 106),
             (.38, .74, .008, {"upperarm_l": .8, "clavicle_l": .2}, 98),
             (.63, 1.02, .001, {"upperarm_l": 1}, 88))
    for k, (lo, hi, lift, w, wide) in enumerate(lames):
        parts.append(plate(f"pauldron_{k}_l", lambda th, t, lift=lift, lo=lo, hi=hi: roof(th, t, lift + .008 * ramp((t - lo) / (hi - lo), .5, 1.0)),
                           (-wide, wide), (lo, hi), 7, 8 if k == 0 else 6, .006,
                           trim=lambda u, v: (u, v * (1 - .14 * ramp(np.abs(u - .5) * 2, .3, 1))), creases=(-58, 0, 58), bones=w, inside=mid))
    upper = limb_tube(UPPER_ARM, .010, power=2, facets=(340, 45, 100, 160, 220, 280))
    parts.append(plate("rerebrace_l", lambda th, t: upper(th, t, .001 + ridge(th, 60, .006, -20) + .004 * ramp(t, .75, .95)), (-125, 105), (.44, .90), 6, 6, .005,
                       creases=upper.folds(-125, 105), bones={"upperarm_l": 1}, inside=(.35, 1.444, -.07), density=.8))
    elbow = np.array([.470, 1.444, -.073])

    def cop(a, b):
        ra, rb = np.radians(a + 50), np.radians(b)
        d = np.stack([np.sin(rb), np.cos(rb) * np.cos(ra), np.cos(rb) * np.sin(ra)], -1)
        d = d * _pyramid(d, (.074, .094, .076))[..., None]
        # Turn the peak back to where the elbow points.
        c, s = np.cos(np.radians(50)), np.sin(np.radians(50))
        return elbow + np.stack([d[..., 0], d[..., 1] * c + d[..., 2] * s, d[..., 2] * c - d[..., 1] * s], -1)

    parts.append(plate("couter_l", cop, (-138, 38), (-54, 54), 7, 7, .005, creases=(-50,), creases_t=(0,), bones={"upperarm_l": .5, "lowerarm_l": .5}, inside=elbow))
    fore = limb_tube(FOREARM, .009, power=2, facets=(320, 20, 80, 140, 200, 260))
    parts.append(plate("vambrace_l", lambda th, t: fore(th, t, .001 + .014 * ramp(t, .28, .12) + .006 * ramp(t, .74, .90) + ridge(th, 60, .009, -40)),
                       (-180, 180), (.13, .88), 7, 9, .005, closed=True, creases=fore.folds(-180, 180), bones={"lowerarm_l": 1}, inside=(.6, 1.44, -.07), density=1.2))
    cuff = Tube([(.690, 1.440, -.068), (.775, 1.439, -.068), (.832, 1.440, -.066)], [.060, .043, .049], [.056, .032, .024], [.046, .031, .024], UP, 2.0, facets=(320, 20, 80, 140, 200, 260))
    parts.append(plate("cuff_l", lambda th, t: cuff(th, t, .002 + ridge(th, 60, .012, -40) * (1 - t)), (-180, 180), (0, .58), 7, 6, .004, closed=True, lip=.008,
                       creases=cuff.folds(-180, 180), bones={"wrist_l": .8, "lowerarm_l": .2}, inside=(.75, 1.44, -.068), density=.8))
    parts.append(plate("hand_plate_l", lambda th, t: cuff(th, t, .003 + ridge(th, 60, .004)), (-78, 78), (.50, 1.05), 5, 6, .004, lip=.006,
                       creases=cuff.folds(-78, 78), bones={"wrist_l": 1}, inside=(.80, 1.42, -.066)))
    for part in parts:
        model.add(part)
        model.add_mirrored(part)
    if haute:
        sign = 1 if haute == "l" else -1

        def fin(th, t):
            # A tall guard standing off the shoulder; a strong shape beside the head.
            foot = roof(th * .66, np.full_like(t, .20), .014) + np.array([0, -.010, 0])
            crest = 1.690 - .135 * (np.abs(th) / 84)
            tip = np.stack([np.full_like(t, .138), crest, -.066 + np.sin(np.radians(th)) * .112], -1)
            bow = np.sin(t * np.pi)[..., None] * np.array([-.016, .0, 0])
            return (foot + (tip - foot) * t[..., None] + bow) * np.array([sign, 1, 1])

        side = haute
        model.add(plate(f"haute_{side}", fin, (-84, 84), (0, 1), 7, 6, .005, creases=(0,), bones={f"clavicle_{side}": .7, f"upperarm_{side}": .3},
                        inside=(sign * .3, 1.5, -.066)))


def leg_armour(model):
    parts = []
    thigh = limb_tube(THIGH, .012, power=2, facets=(348, 50, 110, 180, 230, 290))
    parts.append(plate("cuisse_l", lambda th, t: thigh(th, t, .002 + ridge(th, 60, .012, -12) + .006 * ramp(t, .80, .94)),
                       (-140, 92), (.46, .93), 7, 7, .006, 
                       creases=thigh.folds(-140, 92), bones={"thigh_l": 1}, inside=(.092, .72, .01)))
    knee = np.array([.089, .524, .020])

    def cop(a, b):
        ra, rb = np.radians(a), np.radians(b)
        d = np.stack([-np.sin(ra) * np.cos(rb), np.sin(rb), np.cos(ra) * np.cos(rb)], -1)
        return knee + d * _pyramid(d, (.088, .098, .102))[..., None]

    parts.append(plate("poleyn_l", cop, (-112, 86), (-46, 50), 7, 8, .006, creases=(0, -90), creases_t=(0,), bones={"thigh_l": .5, "calf_l": .5}, inside=knee))
    shin = limb_tube(SHIN, .010, power=2, facets=(0, 58, 116, 180, 244, 302))
    parts.append(plate("greave_l", lambda th, t: shin(th, t, .001 + ridge(th, 58, .016) * (1 - .6 * ramp(t, .6, 1))
                       + .008 * ramp(t, .20, .08) + .012 * ramp(t, .78, .92)),
                       (-180, 180), (.13, .90), 7, 11, .005, closed=True, creases=shin.folds(-180, 180), bones={"calf_l": 1}, inside=(.089, .3, -.01)))
    parts.append(knee_wing())
    for part in parts:
        model.add(part)
        model.add_mirrored(part)


def boot_sculpt():
    """A heavy marching boot: thick sole, heel block, plated foot in overlapping lames, strong ankle."""
    s = Sculpt()
    s.add(loft([(.089, .190, -.040), (.089, .130, -.046), (.089, .085, -.050)], [.054, .054, .056], [.056, .062, .066], [.058, .060, .060], up=(0, 0, 1), power=2.3), 0)
    s.add(ellipsoid((.089, .060, -.066), (.053, .060, .058)), .03)
    s.add(loft([(.089, .092, -.04), (.090, .082, .03), (.091, .062, .10), (.092, .046, .165), (.092, .040, .205)],
               [.052, .057, .062, .056, .036], [.050, .046, .036, .026, .014], [.08, .07, .055, .040, .030], up=UP, power=2.2), .03)
    def steps(p):
        # Lames run across the instep and lie over one another towards the ankle.
        along = p[..., 2] * .86 - p[..., 1] * .5 + .10
        saw = (along / .046) % 1
        plate_ = ramp(p[..., 1], .036, .044) * ramp(p[..., 2], -.040, -.028)
        cuff = ramp(p[..., 1], .118, .121) * .004 + ramp(p[..., 1], .150, .153) * .004
        return .0065 * (1 - saw) ** .7 * plate_ + cuff

    s.displace(steps)
    sole = loft([(.089, .015, -.112), (.089, .015, -.02), (.0915, .015, .10), (.092, .015, .212)], [.046, .050, .062, .040],
                [.017, .015, .016, .015], up=UP, power=5)
    s.add(sole, .004)
    s.add(box((.089, .012, -.078), (.050, .020, .042), round_=.006), .004)
    s.cut(box((.090, -.002, -.018), (.08, .014, .022), round_=.004), .004)
    s.keep(((lambda p: -p[..., 1]), np.full(3, -9.0), np.full(3, 9.0)), .003)
    return s


def knee_wing(side_out=1.0):
    """A fan on the outside of the knee."""
    from lib.hard import cage_part

    c = np.array([.089 + .080 * side_out, .524, .012])
    pts = [c + (-.018, 0, .012), c + (.004, .062, .006), c + (.026, .040, -.046), c + (.030, -.006, -.066), c + (.022, -.046, -.040), c + (.002, -.056, .008)]
    faces = [(0, 2, 1), (0, 3, 2), (0, 4, 3), (0, 5, 4)]
    return cage_part("wing_l", np.array(pts), faces, "steel", thickness=.006, bevel=.0022, segments=1, angle=6,
                     bones={"calf_l": .5, "thigh_l": .5}, density=.8)
