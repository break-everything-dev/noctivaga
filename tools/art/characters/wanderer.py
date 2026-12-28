"""The Wanderer: close grey-metal plate over dark padded cloth, a half-cloak on the left shoulder."""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.clips import Clip
from lib.cloth import Drape, drape, skin
from lib.model import Model, Part, grid_faces
from lib.noise import fbm, smoothstep
from lib.paint import beads, cloth, leather, metal, mix
from lib.sdf import Sculpt, box, capsule, catmull, ellipsoid, half_space, loft, tube

from . import human


def helm_sculpt():
    """A close helm. The Pyramid is only an echo: a pitched, rounded crown and one crest line."""
    s = Sculpt()
    s.add(loft([(0, 1.600, .014), (0, 1.650, .008), (0, 1.710, .001), (0, 1.768, -.006), (0, 1.818, -.016), (0, 1.850, -.026)],
               [.070, .084, .0925, .084, .060, .030], [.084, .101, .108, .099, .070, .032], [.074, .094, .106, .104, .080, .040],
               up=(0, 0, 1), power=2.15, samples=20), 0)
    for side in (-1, 1):
        s.keep(half_space((0, 1.868, 0), (side * .78, .62, .0)), .040)
        s.keep(half_space((0, 1.70, .124), (side * .42, .06, .90)), .030)
    s.add(tube([(0, 1.756, .112), (0, 1.812, .078), (0, 1.850, .010), (0, 1.838, -.066), (0, 1.775, -.112), (0, 1.690, -.114)],
               [.009, .014, .017, .017, .013, .007], flat=(1, .32), up=(1, 0, 0), samples=30), .008)            # crest
    s.add(tube([(0, 1.752, .121), (.040, 1.750, .110), (.076, 1.742, .070), (.096, 1.732, .010), (.092, 1.728, -.050)],
               [.0085, .0085, .008, .007, .004], samples=24), .006, True)                                       # brow band
    for y, out, high in ((1.640, .000, .026), (1.612, .007, .026), (1.584, .016, .024)):                        # neck lames
        s.add(loft([(0, y + high, -.026), (0, y, -.030 - out * .5), (0, y - .006, -.031 - out * .55)], [.081, .087 + out, .089 + out], [.02] * 3,
                   [.078, .086 + out, .088 + out], up=(0, 0, 1), power=2.2, samples=9), .002)
    s.displace(lambda p: .0050 * cheek(p))
    s.cut(loft([(0, 1.746, .115), (0, 1.728, .115), (0, 1.690, .115), (0, 1.640, .115), (0, 1.590, .115)], [.030, .042, .037, .028, .024], [.10] * 5,
               [.050, .058, .060, .058, .050], up=(0, 0, 1), power=2.6, samples=20), .003)
    s.cut(ellipsoid((0, 1.565, -.004), (.066, .036, .068)), .006)
    return s


def cheek(p):
    """0..1 mask of the cheek plates: hinged at the temple, pointed towards the chin."""
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    back = z - (-.020 + (1.735 - y) * .42)
    top = 1.734 - .10 * (z - .02).clip(0) - y
    low = y - (1.606 + (.10 - z).clip(0) * .30)
    inside = np.minimum(np.minimum(back, top), low)
    return human.ramp(inside, 0, .0025) * (x > .018)


def face_sculpt():
    """Barely seen: calm planes at the back of the helm's opening."""
    s = Sculpt()
    s.add(ellipsoid((0, 1.700, .000), (.050, .060, .062)))
    s.add(ellipsoid((0, 1.645, .010), (.040, .045, .052)), .03)
    s.add(capsule((0, 1.704, .062), (0, 1.668, .076), .006, .0105), .012)
    s.add(tube([(.010, 1.716, .064), (.028, 1.718, .058), (.044, 1.708, .040)], [.006, .007, .005]), .010, True)
    s.cut(ellipsoid((.025, 1.699, .066), (.015, .008, .012)), .010, True)
    s.add(ellipsoid((0, 1.643, .062), (.020, .006, .008)), .008)
    return s


# -- cloak ------------------------------------------------------------------

CHAINS = (.07, .29, .51, .73, .94)          # across the cloak, front left to right back
JOINTS = (.20, .40, .60, .80, 1.0)          # down the cloak
TEAR = .60                                  # where the hem is torn


def arms_down(skel, angle=74):
    """Global (rot, pos) of a relaxed stand, used to drape the cloak and to bake shadows."""
    clip = Clip(skel, skel.rest_q[None], skel.rest_t[None])
    clip = clip.turn("upperarm_l", z=-angle).turn("upperarm_r", z=angle)
    rot, pos = clip.fk()
    return rot[0], pos[0]


def cloak(model, skel):
    """A half-cloak over the left shoulder and back, really draped, with its own bones."""
    # It falls over a plain bust that fills the gap between arm and body, so it hangs instead of snagging.
    bust = Sculpt()
    bust.add(loft([(0, 1.56, -.05), (.01, 1.505, -.05), (.02, 1.42, -.045), (.03, 1.25, -.04), (.03, 1.02, -.03), (.03, .75, -.02), (.03, .35, -.02)],
                  [.095, .20, .295, .325, .325, .315, .33], [.08, .115, .155, .165, .175, .19, .21], [.09, .125, .165, .175, .185, .205, .235],
                  up=(0, 0, 1), power=2.3, samples=36))
    body = human.reduce(*bust.mesh(.016), 2600)
    nu, nv = 64, 40
    u, t = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij")
    neck = catmull([(.060, 1.512, .070), (.112, 1.522, .012), (.118, 1.530, -.060), (.078, 1.536, -.128),
                    (.004, 1.536, -.154), (-.062, 1.528, -.146), (-.112, 1.508, -.122)], 120)
    at = lambda x: np.stack([np.interp(x, np.linspace(0, 1, len(neck)), neck[:, k]) for k in range(3)], -1)
    angle = np.radians(28 + 172 * u)
    length = .74 + .22 * human.ramp(u, .10, .50) - .10 * human.ramp(u, .75, 1.0)
    out = np.stack([np.sin(angle) * .90, np.full_like(u, .30), np.cos(angle) * .90], -1)
    start = at(u) + out * (length * t)[..., None]
    pinned = np.zeros((nu, nv), bool)
    pinned[:, 0] = True
    settled = drape(start, pinned, [body], frames=75, mass=.7, stiffness=22, bend=4.0, friction=2)
    sheet = Drape(settled, .8)

    for c, at_u in enumerate(CHAINS):
        points = sheet.at(np.full(5, at_u), np.array(JOINTS))
        for k in range(4):
            parent = "spine_top" if k == 0 else f"cloak_{'abcde'[c]}_{k}"
            skel.add(f"cloak_{'abcde'[c]}_{k + 1}", parent, points[k], points[k + 1] - points[k], (0, 0, -1))
    # An old tear at the hem, two fingers deep, never mended.
    columns = np.unique(np.concatenate([np.linspace(0, 1, 25), [TEAR - .010, TEAR, TEAR + .012]]))
    part = sheet.sheet("cloak", 0, 0, .007, "wool", material="cloak", flip=outward(sheet), u=columns, v=np.linspace(0, 1, 18),
                       hem=lambda u: 1 - .115 * np.clip(1 - np.abs(u - TEAR) / .011, 0, 1) - .012 * (fbm(np.stack([u * 9, u * 0, u * 0], -1), 1.0, 2) + .4))
    part.weights = cloak_weights(skel, part.st[:, 0], part.st[:, 1])
    model.add(part)

    # The rolled collar that hides the gathered edge.
    ring = tube([p for p in neck[::12]] + [neck[-1]], [.020, .025, .027, .027, .027, .027, .026, .025, .024, .022, .016], samples=30)
    roll = Sculpt().add(ring, 0).displace(lambda p: .009 * fbm(p * (1, 1.6, 1), .045, 2, seed=5))
    collar = human.sculpt_part("collar", roll, skel, "wool", 620, .005, bones={"spine_top": 1}, material="cloak")
    collar.st = np.stack([collar.verts[:, 0] * 2, collar.verts[:, 1] * 2, np.full(len(collar.verts), 3.0)], 1)
    model.add(collar)
    return sheet


def outward(sheet):
    """Whether the sheet's own normal points at the body and has to be flipped."""
    # Judged near the shoulders: lower down the folds double back on themselves.
    u, v = (a.ravel() for a in np.meshgrid(np.linspace(.1, .9, 17), np.linspace(.08, .28, 5)))
    return float(np.sum(sheet.normal(u, v) * (sheet.at(u, v) - (.02, 1.30, -.04)))) < 0


def cloak_weights(skel, u, v):
    w = np.zeros((len(u), len(skel.names)))
    held = 1 - human.ramp(v, JOINTS[0] - .13, JOINTS[0] + .07)
    front = 1 - human.ramp(u, .10, .45)
    w[:, skel.index["spine_top"]] = held * (1 - .35 * front)
    w[:, skel.index["clavicle_l"]] = held * .35 * front
    c = np.interp(u, CHAINS, range(5))
    s = np.clip((v - JOINTS[0]) / (JOINTS[1] - JOINTS[0]), 0, 3.999)
    for i in range(5):
        across = np.clip(1 - np.abs(c - i), 0, 1)
        for k in range(4):
            lower = human.ramp(s, k - .3, k + .3) if k else 1.0
            upper = 1 - human.ramp(s, k + .7, k + 1.3) if k < 3 else 1.0
            w[:, skel.index[f"cloak_{'abcde'[i]}_{k + 1}"]] += (1 - held) * across * lower * upper
    return w / w.sum(1, keepdims=True)


# -- what he carries ----------------------------------------------------------

def gear(model, skel, sheet):
    """Blanket roll high on the shoulders, scrip at the right hip on a strap that crosses the cloak.

    The strap lies in the cloak's own surface, so it moves with it.
    """
    # Strap: a path in cloak coordinates, then on to the hip.
    path = catmull([(.40, .03), (.52, .14), (.66, .29), (.80, .43), (.90, .52), (.965, .575)], 40)
    over = sheet.at(path[:, 0], path[:, 1])
    n = sheet.normal(path[:, 0], path[:, 1]) * (-1 if outward(sheet) else 1)
    line = over + n * .011
    hip = np.array([-.196, 1.002, -.095])
    tail = catmull([line[-1], (line[-1] + hip) / 2 + (-.018, .0, -.018), hip], 10)[1:]
    side = np.vstack([n, np.linspace(n[-1], (-.80, .0, -.60), len(tail))])
    line = np.vstack([line, tail])
    loose = cloak_weights(skel, path[:, 0], path[:, 1])
    pelvis = np.zeros(len(skel.names))
    pelvis[skel.index["pelvis"]] = 1
    blend = np.linspace(0, 1, len(tail) + 1)[1:, None]
    weights = np.vstack([loose, loose[-1] * (1 - blend) + pelvis * blend])
    model.add(ribbon("strap", line, side, .019, .0045, weights, "leather"))
    model.add(flower(line[17], side[17], weights[17]))

    bag = Sculpt()
    tilt = quat.euler(y=38, z=-4)
    c = np.array([-.198, .905, -.120])
    bag.add(box(c, (.094, .080, .036), tilt, .026))
    bag.add(box(c + quat.rotate(tilt, np.array([0, .022, -.010])), (.099, .060, .034), tilt, .022), .004)            # flap
    bag.add(box(c + quat.rotate(tilt, np.array([0, -.032, -.046])), (.012, .020, .004), tilt, .003), .003)          # tongue
    bag.displace(lambda p: .0045 * fbm(p, .06, 2, seed=9))
    model.add(human.sculpt_part("scrip", bag, skel, "leather", 700, .005, bones={"pelvis": .75, "thigh_r": .25}, density=1.3))

    a, b = np.array([-.205, 1.462, -.196]), np.array([.150, 1.442, -.215])
    axis = quat.normalize(b - a)
    roll = Sculpt()
    roll.add(capsule(a, b, .056))
    roll.keep(half_space(a - axis * .006, -axis), .012).keep(half_space(b + axis * .006, axis), .012)
    up, back = np.array([0, 1.0, 0]), np.array([0, 0, 1.0])
    ends = [a + (b - a) * k for k in (.26, .74)]

    def spiral(p):
        q = p - a
        t = q @ axis
        r = np.hypot(q @ up, q @ back)
        turn = np.arctan2(q @ up, q @ back) / (2 * np.pi)
        cap = human.ramp(np.abs(t - np.linalg.norm(b - a) / 2), .175, .182)
        coil = ((r / .013 + turn) % 1)
        cinch = sum(np.exp(-((t - np.linalg.norm(b - a) * k) / .016) ** 2) for k in (.26, .74))
        return .0045 * np.abs(coil - .5) * 2 * cap - .008 * cinch * (1 - cap) + .004 * fbm(p, .05, 2, seed=3) * (1 - cap)

    roll.displace(spiral)
    model.add(human.sculpt_part("roll", roll, skel, "blanket", 1100, .005, bones={"spine_top": 1}, density=1.0))
    for k, e in enumerate(ends):
        angle = np.linspace(0, 2 * np.pi, 19)
        ring = e + (np.cos(angle)[:, None] * up + np.sin(angle)[:, None] * back) * .0515
        model.add(ribbon(f"cinch_{k}", ring, quat.normalize(ring - e), .013, .004, {"spine_top": 1.0}, "leather", density=.7))
    # Shoulder strap of the roll: over the collar to the breast on the right.
    over = catmull([ends[0] + (0, .052, -.018), (-.098, 1.552, -.135), (-.094, 1.560, -.060), (-.090, 1.530, .030), (-.088, 1.462, .080), (-.086, 1.395, .108)], 24)
    out = np.gradient(over, axis=0)
    out = quat.normalize(np.cross(out, (1.0, 0, 0)))
    out *= np.sign(np.sum(out * (over - (0, 1.44, -.05)), 1, keepdims=True))
    model.add(ribbon("roll_strap", over, out, .015, .004, {"spine_top": .8, "clavicle_r": .2}, "leather", density=.8))


def ribbon(name, line, outward_, half, thick, weights, paint, density=1.0):
    """A strap with a rectangular section swept along a line."""
    along = quat.normalize(np.gradient(line, axis=0))
    outward_ = quat.normalize(outward_ - along * np.sum(outward_ * along, 1, keepdims=True))
    across = np.cross(along, outward_)
    section = np.array([(-1, .5), (-.86, 1), (.86, 1), (1, .5), (1, -.2), (-1, -.2), (-1, .5)])
    m, k = len(line), len(section)
    p = line[:, None] + across[:, None] * (section[:, 0] * half)[None, :, None] + outward_[:, None] * (section[:, 1] * thick)[None, :, None]
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    round_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(section * (half, thick), axis=0), axis=1))])
    uv = np.stack(np.meshgrid(run, round_, indexing="ij"), -1).reshape(-1, 2)
    faces = grid_faces(m, k)
    verts = p.reshape(-1, 3)
    centre = np.repeat(line, k, 0)
    tri = verts[faces]
    if np.mean(np.sum(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]) * (verts - centre)[faces[:, 0]], 1)) < 0:
        faces = faces[:, ::-1]
    edge = np.tile(section[:, 0] * half, m)
    st = np.stack([uv[:, 0], edge, np.full(len(uv), half), np.full(len(uv), run[-1])], 1)
    part = Part(name, verts, faces, paint, uv=uv, st=st, density=density)
    part.data["island"] = np.zeros(len(verts), int)
    if isinstance(weights, dict):
        part.bones = weights
    else:
        part.weights = np.repeat(weights, k, 0)
    return part


def flower(at, out, weight):
    """The one bright thing he owns: a small yellow flower, stitched to the strap."""
    out = quat.normalize(out)
    x = quat.normalize(np.cross(out, (0, 1, 0)))
    y = np.cross(out, x)
    verts, faces, st = [at + out * .0085], [], [(0, 0)]
    petals = 7
    for k in range(petals):
        a = 2 * np.pi * k / petals
        for da, r, lift in ((-.17, .010, .0095), (-.34, .019, .0135), (0, .0245, .0110), (.34, .019, .0135), (.17, .010, .0095)):
            d = x * np.cos(a + da) + y * np.sin(a + da)
            verts.append(at + d * r + out * lift)
            st.append((r / .0245, k))
        b = 1 + 5 * k
        faces += [(0, b, b + 4), (b, b + 1, b + 2), (b, b + 2, b + 4), (b + 4, b + 2, b + 3)]
    verts = np.array(verts)
    faces = np.array(faces)
    fn = np.cross(verts[faces[:, 1]] - verts[faces[:, 0]], verts[faces[:, 2]] - verts[faces[:, 0]])
    faces = np.where((fn @ out)[:, None] < 0, faces[:, ::-1], faces)
    part = Part("flower", verts, faces, "flower", uv=np.stack([(verts - at) @ x, (verts - at) @ y], 1), st=np.array(st, float), density=6.0)
    part.weights = np.repeat(weight[None], len(verts), 0)
    return part


# -- model ------------------------------------------------------------------

def build(skel):
    model = Model("wanderer", skel)
    # Where Naani is attached while he carries her; upright and facing his way at rest.
    skel.add("carry", "spine_top", (.20, 1.05, .22), (0, 1, 0), (0, 0, 1))
    suit = human.sculpt_part("suit", human.body_sculpt(feet=False), skel, "quilt", 4000, .007, weight_radii=human.radii(), density=.6)
    hide_covered(suit)
    model.add(suit)
    glove_ = human.sculpt_part("glove_l", human.hand_sculpt(skel, 1.10, plated=True), skel, "glove", 1300, .003,
                              weight_radii=human.radii(True), smooth=3)
    boot = human.sculpt_part("boot_l", human.boot_sculpt(), skel, "boot", 900, .004,
                             weight_radii={"calf_l": .05, "foot_l": .05, "ball_l": .05}, smooth=4)
    glove_.data["bones"] = (skel.rest_global()[1], skel)
    for part in (glove_, boot):
        model.add(part)
        model.add_mirrored(part)
    human.torso_armour(model)
    human.skirt(model, skel, paint="quilt")
    human.arm_armour(model)
    human.leg_armour(model)
    model.add(human.sculpt_part("helm", helm_sculpt(), skel, "steel", 2700, .003, bones="head", density=2.2))
    model.add(human.sculpt_part("face", face_sculpt(), skel, "skin", 500, .004, bones="head", density=.6))
    gear(model, skel, cloak(model, skel))
    return model


def hide_covered(suit):
    """Drop the under-suit where plate always covers it."""
    v = suit.verts
    hidden = ((v[:, 1] > 1.06) & (v[:, 1] < 1.38) & (np.abs(v[:, 0]) < .135)) | (v[:, 1] < .45) | (np.abs(v[:, 0]) > .60)
    faces = suit.faces[~hidden[suit.faces].all(1)]
    used, faces = np.unique(faces, return_inverse=True)
    suit.verts, suit.weights, suit.faces = v[used], suit.weights[used], faces.reshape(-1, 3)


# -- surfaces ---------------------------------------------------------------

def slits(across, along, first, last, pitch, high, wide):
    """A column of embrasures. wide(0..1) gives the half-width from the first row to the last."""
    row = (along - first) / pitch
    inside = (row > -.5) & (row < (last - first) / pitch + .5)
    k = np.clip(np.round(row), 0, None)
    half = wide(np.clip(k * pitch / (last - first), 0, 1))
    d = np.maximum(np.abs(across) - half, np.abs(row - k) * pitch - high / 2)
    return np.where(inside, 1 - smoothstep(-.0008, .0008, d), 0), np.where(inside, 1 - smoothstep(.0005, .0045, d), 0)


def steel(s):
    metal(s, seed=3)
    if s.name != "helm":
        s.height += beads(s, inset=.0055, width=.0035, height=.0014)
    x, y = s.p[:, 0], s.p[:, 1]
    lit, frame = np.zeros(len(x)), np.zeros(len(x))
    if s.name == "back":
        lit, frame = slits(x, y, 1.150, 1.430, .020, .0070, lambda k: .0165 - .0065 * k)
    elif s.name.startswith("belly"):
        lit, frame = slits(x + 9 * (s.p[:, 2] > -.02), y, 1.010, 1.130, .020, .0070, lambda k: .021 - .004 * k)
    elif s.name == "helm":
        lit, frame = slits(x + 9 * (s.p[:, 2] > -.08), y, 1.578, 1.690, .016, .0045, lambda k: .0150 - .0105 * k)
    elif s.name.startswith("greave"):
        around = np.minimum(s.st[:, 0], s.st[:, 2] - s.st[:, 0]) + 9 * (s.st[:, 0] < 0)
        lit, frame = slits(around, s.st[:, 1], .050, .150, .020, .0050, lambda k: .015 - .010 * k)
    elif s.name.startswith("vambrace"):
        around = s.st[:, 0] - s.st[:, 2] * (140 / 360)
        lit, frame = slits(around + 9 * (s.st[:, 0] < 0), s.st[:, 1], .045, .125, .020, .0045, lambda k: .011 - .007 * k)
    s.height += -.0030 * lit + .0010 * (frame - lit)
    s.glow[:] = lit[:, None]
    if s.name.startswith(("pauldron", "couter", "poleyn", "belly", "gorget")):
        # Light leaking from under the plate above.
        leak = smoothstep(.62, .98, s.cavity) * (s.st[:, 0] >= 0) * .55
        s.glow[:] = np.maximum(s.glow, leak[:, None])
    s.color = mix(s.color, (.02, .016, .012), lit)
    s.metal *= 1 - lit


def quilt(s):
    """Padded under-cloth with stitched channels."""
    cloth(s, (.040, .041, .046), seed=11)
    p = s.p
    if s.name.startswith("skirt"):
        a, b = s.st[:, 0] / .034, s.st[:, 1] / .034
    else:
        limb = np.abs(p[:, 0]) > .2
        a = np.where(limb, np.arctan2(p[:, 1] - 1.445, p[:, 2] + .07) * 2.2, np.arctan2(p[:, 0] - np.sign(p[:, 0]) * .09 * (p[:, 1] < .9), p[:, 2]) * 3.2)
        b = np.where(limb, np.abs(p[:, 0]) / .034, p[:, 1] / .034)
    u, v = a + b, a - b
    d = np.minimum(np.abs(u - np.round(u)), np.abs(v - np.round(v)))
    puff = np.sqrt(np.clip(d * 2, 0, 1))
    s.height += .0042 * puff
    s.color *= (.62 + .38 * puff)[:, None]


def plated(s, where, base):
    """Leather with steel wherever `where` is 1."""
    leather(s, base, seed=5)
    keep = s.height.copy(), s.color.copy(), s.rough.copy(), s.metal.copy()
    metal(s, seed=8)
    for name, old in zip(("height", "color", "rough", "metal"), keep):
        setattr(s, name, mix(old, getattr(s, name), where))


def boot(s):
    y, z = s.p[:, 1], s.p[:, 2]
    plated(s, smoothstep(.036, .042, y) * smoothstep(-.045, -.035, z) * smoothstep(.150, .146, y), (.050, .038, .030))
    s.color[y < .030] *= .5


def glove(s):
    plated(s, human.finger_plates(s.p, *s.part.data["bones"]), (.060, .045, .034))


def blanket(s):
    cloth(s, (.105, .085, .066), weave=.0032, seed=31, coarse=2.0, faded=(.20, .17, .135))
    along = s.p[:, 0]
    stripe = np.abs(((along / .118) % 1) - .5) < .07
    s.color = mix(s.color, (.050, .020, .016), stripe * .75)


def flower_shade(s):
    core = smoothstep(.34, .22, s.st[:, 0])
    s.color = mix(np.tile((.95, .62, .035), (len(s.p), 1)) * (.75 + .25 * s.st[:, :1]), (.42, .16, .01), core)
    s.rough[:] = .6


def skin_shade(s):
    s.color = np.tile((.30, .185, .135), (len(s.p), 1)) * (1 + .12 * fbm(s.p, .02, 3))[:, None]
    s.rough[:] = .55


def strap_leather(s):
    leather(s, (.085, .055, .036), seed=6)
    if s.part.st is not None and len(s.st) and s.name.startswith(("strap", "roll_strap", "cinch")):
        near = np.abs(s.st[:, 2] - np.abs(s.st[:, 1]) - .0035)
        thread = (near < .0009) & (np.sin(s.st[:, 0] / .0011) > -.1)
        s.color = mix(s.color, (.30, .25, .17), thread * .8)
        s.height += -.0009 * smoothstep(.0022, .0, near) + .0008 * thread
    if s.name == "scrip":
        # The Mark of Honour: a small pyramid with a star over it, in pale thread.
        q = quat.rotate(quat.inv(quat.euler(y=38, z=-4)), s.p - (-.198, .912, -.120))
        x, y = q[:, 0], q[:, 1]
        tri = np.maximum(np.abs(x) - (.020 - (y + .016) * .62), -(y + .016))
        mark = (np.abs(tri) < .0017) | (np.abs(tri + .007) < .0010) | (np.hypot(x, y - .025) < .0032)
        mark &= q[:, 2] < 0
        s.color = mix(s.color, (.42, .36, .24), mark * .85)
        s.height += .0007 * mark


def wool(s):
    """Heavy charcoal wool outside, dull madder lining inside, a band of small pyramids at the hem."""
    side = s.st[:, 2]
    lining = (side > .5) & (side < 1.5)
    size = s.part.data.get("size", (2.0, .85))
    flat = np.stack([s.st[:, 0] * size[0], s.st[:, 1] * size[1]], 1) if s.name == "cloak" else s.st[:, :2]
    keep, s.st = s.st, flat
    cloth(s, (.052, .050, .050), weave=.0024, seed=21, coarse=1.6, faded=(.115, .108, .100))
    s.st = keep
    grime = smoothstep(.55, 1.0, keep[:, 1] + .18 * fbm(s.p, .09, 4, seed=4)) * (s.name == "cloak")
    s.color = mix(s.color, (.085, .072, .060), .55 * grime)
    s.color[lining] *= np.array([2.1, .62, .48])
    if s.name == "cloak":
        up = (1 - keep[:, 1]) * size[1]
        tooth = np.abs(((flat[:, 0] / .030) % 1) - .5) * 2
        band = (up > .030) & (up < .030 + .024 * (1 - tooth)) & ~lining
        line = (np.abs(up - .022) < .0016) | (np.abs(up - .062) < .0016)
        thread = (band | (line & ~lining)) * (.65 + .35 * np.sin(flat[:, 0] / .0011) ** 2)
        patch = np.maximum(np.abs(flat[:, 0] / size[0] - .735) * size[0] / .038, np.abs(up - .150) / .046)
        sewn = (patch < 1) & ~lining
        stitch = (np.abs(patch - .90) < .035) & (np.sin((flat[:, 0] + up) / .0016) > -.2) & ~lining
        s.color = mix(s.color, s.color * (1.7, 1.55, 1.35), sewn * .8)
        s.color = mix(s.color, (.26, .22, .16), stitch * .8)
        s.height += .0010 * sewn + .0005 * stitch
        scorch = np.exp(-((flat[:, 0] / size[0] - TEAR) * size[0] / .075) ** 2) * smoothstep(.26, .06, up) * (.7 + .5 * fbm(s.p, .03, 3))
        s.color = mix(s.color, (.012, .010, .009), np.clip(scorch, 0, .85))
        s.height += .0006 * thread
        s.color = mix(s.color, (.23, .205, .165), .75 * thread * (1 - .6 * grime))


SHADERS = {"steel": steel, "quilt": quilt, "leather": strap_leather, "boot": boot, "glove": glove, "blanket": blanket, "flower": flower_shade, "skin": skin_shade, "wool": wool}
GLOW = (1.0, .62, .30)
MATERIALS = {"main": dict(emissive=GLOW, strength=2.0), "cloak": dict(double_sided=False, metallic=0.0)}


def bake_pose(model):
    """Shadows are baked with the arms down, as the cloak hangs."""
    dense = np.zeros((len(model.v), len(model.skel.names)))
    np.put_along_axis(dense, model.joint.astype(int), model.weight, 1)
    return skin(model.v, dense, model.skel, arms_down(model.skel))[0]


def proportions(p):
    """Longer legs, narrower hips, a smaller head: about seven and three quarter heads tall."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    legs = .062
    out = np.empty_like(p)
    slim = 1 - .10 * human.ramp(y, .15, .72) * (1 - human.ramp(y, 1.02, 1.28))
    crown = human.ramp(y, 1.50, 1.60)
    out[..., 0] = x * slim * (1 - .05 * crown * (np.abs(x) < .2))
    out[..., 1] = np.where(y < .93, y * (1 + legs), y + .93 * legs) - .05 * np.maximum(y - 1.56, 0)
    out[..., 2] = z * (1 - .04 * crown)
    return out * .968


def motion(model, m2m):
    from . import wanderer_motion

    return wanderer_motion.make(model, m2m)
