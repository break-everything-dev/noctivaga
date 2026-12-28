"""Small and sculpted things that need textures of their own. Each function returns (parts, shaders, options)."""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.model import Part, plate
from lib.noise import cells, fbm, smoothstep
from lib.paint import cloth, leather, mix
from lib.sdf import Sculpt, box, ellipsoid, half_space, loft

from characters.human import ramp, reduce

FLOOR = ((lambda p: -p[..., 1]), np.full(3, -9.0), np.full(3, 9.0))


def sculpted(name, form, paint, triangles, voxel, **kwargs):
    v, f = reduce(*form.mesh(voxel), triangles)
    return Part(name, form.project(v, 1, voxel), f, paint, form=form, **kwargs)


def fire_hole():
    """A low lip of clinker, 1.7 m across, over red fire. Emission shows the fire's bed; put flame and light at the origin."""
    rng = np.random.default_rng(2)
    s = Sculpt()
    s.add((lambda p: np.hypot(np.hypot(p[..., 0], p[..., 2]) - .56, (p[..., 1] + .02) * 1.25) - .20, np.array([-.8, -.25, -.8]), np.array([.8, .25, .8])), 0)
    for k in range(17):
        a, r = 2 * np.pi * k / 17 + rng.normal(0, .08), rng.uniform(.46, .74)
        size = rng.uniform(.07, .17, 3) * (1, .8, 1)
        s.add(box((np.sin(a) * r, rng.uniform(.02, .12), np.cos(a) * r), size, quat.euler(*rng.uniform(-40, 40, 3)), .03), .035)
    s.add(ellipsoid((0, -.085, 0), (.56, .125, .56)), .05)
    s.displace(lambda p: .022 * fbm(p, .16, 4, seed=1) - .020 * (1 - smoothstep(.02, .16, np.subtract(*cells(p, .15, 3)[1::-1]))))
    s.keep((lambda p: -p[..., 1] - .05, np.full(3, -9.0), np.full(3, 9.0)), .01)

    def paint(t):
        p = t.p
        r = np.hypot(p[:, 0], p[:, 2])
        d1, d2, ident = cells(p, .15, 3)
        big, fine = fbm(p, .14, 4, seed=5), fbm(p, .02, 3, seed=6)
        color = np.tile((.055, .046, .042), (len(p), 1)) * (1 + .5 * big + .3 * fine + .4 * (ident - .5))[:, None]
        color = mix(color, (.17, .155, .14), .5 * smoothstep(.1, .5, fine + .4 * big) * smoothstep(.2, .8, t.n[:, 1]))
        t.height += .003 * fine - .004 * (1 - smoothstep(.0, .10, d2 - d1))
        heat = np.clip(1.25 - r / .50, 0, 1) + .75 * (1 - smoothstep(.0, .07, d2 - d1)) * np.clip(1.35 - r / .62, 0, 1)
        heat = np.clip(heat * (.75 + .6 * fbm(p, .06, 3, seed=8)), 0, 1.2)
        t.color, t.rough[:] = color * (1 - .6 * np.clip(heat, 0, 1))[:, None], .92
        t.glow = np.clip(np.stack([heat ** 1.1, .30 * heat ** 2.2, .05 * heat ** 4], 1), 0, 1)

    return [sculpted("vent", s, "clinker", 3400, .014)], {"clinker": paint}, dict(emissive=(1, 1, 1), strength=3.0, size=1024, metallic=0.0)


def scrip():
    """The satchel, 20 cm, for putting down and opening. Its strap lies coiled behind it."""
    from characters.wanderer import ribbon, strap_leather

    s = Sculpt()
    s.add(box((0, .080, 0), (.094, .080, .036), None, .026))
    s.add(box((0, .102, .010), (.099, .060, .034), None, .022), .004)
    s.add(box((0, .048, .046), (.012, .020, .004), None, .003), .003)
    s.displace(lambda p: .0045 * fbm(p, .06, 2, seed=9)).keep(FLOOR, .004)
    a = np.linspace(0, 1, 44)
    turn = 2 * np.pi * a * 1.6
    line = np.stack([-.02 + np.cos(turn) * (.13 - .03 * a), .006 + .010 * a + .010 * np.sin(np.pi * a) ** 8, -.075 - np.sin(turn) * (.045 - .012 * a)], 1)
    line = np.vstack([[(.098, .12, -.005), (.118, .075, -.02), (.122, .02, -.045)], line])

    def hide(t):
        leather(t, (.085, .055, .036), seed=6)
        x, y = t.p[:, 0], t.p[:, 1] - .112
        tri = np.maximum(np.abs(x) - (.020 - (y + .016) * .62), -(y + .016))
        mark = ((np.abs(tri) < .0017) | (np.abs(tri + .007) < .0010) | (np.hypot(x, y - .025) < .0032)) & (t.p[:, 2] > .02)
        t.color = mix(t.color, (.42, .36, .24), mark * .85)
        t.height += .0007 * mark

    up = np.tile((0, 1.0, 0), (len(line), 1))
    up[:3] = (1, 0, 0)
    return ([sculpted("bag", s, "hide", 900, .005, density=1.3), ribbon("strap", line, up, .019, .0045, {}, "leather")], {"hide": hide, "leather": strap_leather}, dict(size=1024, metallic=0.0))


def cloak_bundle():
    """His cloak, folded and strapped: 46 cm, to lie on the ground or under a head."""
    s = Sculpt()
    s.add(box((0, .062, 0), (.225, .062, .150), None, .055))
    fold = lambda p: .010 * np.sin((p[..., 1] + .02 * fbm(p, .12, 2, seed=2)) / .031 * 2 * np.pi) * ramp(p[..., 2], .06, .12) + .010 * fbm(p * (1, 2, 1), .10, 3, seed=3)
    strap = lambda p: -.011 * (np.exp(-((p[..., 0] - .11) / .020) ** 2) + np.exp(-((p[..., 0] + .11) / .020) ** 2))
    s.displace(lambda p: fold(p) + strap(p)).keep(FLOOR, .01)

    def wool(t):
        cloth(t, (.052, .050, .050), weave=.0024, seed=21, coarse=1.6, faded=(.115, .108, .100))
        layer = ((t.p[:, 1] + .02 * fbm(t.p, .12, 2, seed=2)) / .031) % 1
        inside = (layer > .60) & (layer < .86) & (t.p[:, 2] > .09)
        t.color[inside] = (.105, .031, .024)
        bands = np.minimum(np.abs(t.p[:, 0] - .11), np.abs(t.p[:, 0] + .11))
        keep = t.color.copy(), t.rough.copy(), t.height.copy()
        leather(t, (.085, .055, .036), seed=7)
        on = smoothstep(.0145, .0135, bands)
        t.color, t.rough, t.height = mix(keep[0], t.color, on), mix(keep[1], t.rough, on), keep[2] + .003 * on

    return [sculpted("bundle", s, "wool", 1500, .0065)], {"wool": wool}, dict(size=1024, metallic=0.0)


def stone_throwable():
    """A fist-sized stone, 7 cm, origin at its middle. Hers is the same one."""
    s = Sculpt().add(ellipsoid((0, 0, 0), (.036, .027, .031)))
    for n in ((.8, .5, .2), (-.6, .7, .4), (.1, -.8, .6), (-.4, -.3, -.9), (.5, .2, -.8)):
        d = quat.normalize(np.array(n))
        s.keep(half_space(d * .0275, d), .006)
    s.displace(lambda p: .0022 * fbm(p, .022, 3, seed=4))

    def rock(t):
        fine = fbm(t.p, .006, 4, seed=5)
        t.height += .0005 * fine
        t.color = np.tile((.120, .112, .106), (len(t.p), 1)) * (1 + .5 * fine + .3 * fbm(t.p, .03, 2, seed=6))[:, None]
        t.color = mix(t.color, (.26, .245, .23), .6 * np.clip(t.edge, 0, 1))
        t.rough[:] = .85

    return [sculpted("stone", s, "rock", 320, .003)], {"rock": rock}, dict(size=512, metallic=0.0)


# Chalk letters as strokes on a unit body: x to the right, y up, baseline 0, x-height 1.
LETTERS = {
    "G": [[(1.0, 1.65), (.6, 1.95), (.15, 1.6), (.0, .9), (.2, .2), (.65, .0), (1.0, .35), (1.0, .85), (.6, .85)]],
    "o": [[(.5, 1.0), (.1, .8), (.05, .3), (.4, .0), (.8, .2), (.85, .7), (.5, 1.0)]],
    "d": [[(.8, .8), (.4, 1.0), (.05, .6), (.15, .1), (.5, .0), (.8, .4)], [(.82, 2.0), (.80, 1.0), (.84, .0)]],
    "n": [[(.1, 1.0), (.1, .0)], [(.1, .7), (.45, 1.0), (.75, .8), (.78, .0)]],
    "e": [[(.08, .55), (.8, .6), (.6, 1.0), (.2, .9), (.05, .45), (.3, .02), (.8, .15)]],
    "w": [[(.0, 1.0), (.25, .0), (.5, .75), (.75, .0), (1.05, 1.05)]],
    "s": [[(.7, .9), (.3, 1.0), (.1, .75), (.6, .45), (.65, .12), (.3, .0), (.02, .15)]],
    "l": [[(.2, 2.0), (.15, .8), (.2, .1), (.4, .0)]],
    "k": [[(.1, 2.0), (.1, .0)], [(.7, 1.0), (.12, .45), (.75, .0)]],
    "h": [[(.1, 2.0), (.1, .0)], [(.1, .65), (.45, 1.0), (.72, .75), (.74, .0)]],
    "a": [[(.75, .9), (.35, 1.0), (.05, .55), (.2, .05), (.55, .1), (.75, .6)], [(.76, 1.0), (.75, .2), (.95, .0)]],
    "r": [[(.1, 1.0), (.12, .0)], [(.12, .6), (.4, .98), (.7, .92)]],
}


def handwriting(text, x, y, size, seed=0):
    """Polylines for a line of text, slightly unsteady."""
    rng = np.random.default_rng(seed)
    out = []
    for letter in text:
        if letter == " ":
            x += size * .85
            continue
        lift = rng.normal(0, .05)
        for stroke in LETTERS[letter]:
            q = np.array(stroke, float) + rng.normal(0, .025, (len(stroke), 2))
            out.append(np.stack([x + (q[:, 0] + .10 * q[:, 1]) * size, y + (q[:, 1] + lift) * size], 1))
        x += size * (1.45 if letter in "wG" else 1.18 if letter not in "l" else .72)
    return out


def near_strokes(xy, strokes):
    """Distance from points to the nearest of many polylines."""
    from lib.sdf import catmull

    best = np.full(len(xy), 9.0)
    for line in strokes:
        line = catmull(line, 6 * len(line))
        for a, b in zip(line[:-1], line[1:]):
            ab = b - a
            h = np.clip((xy - a) @ ab / max(ab @ ab, 1e-12), 0, 1)
            best = np.minimum(best, np.linalg.norm(xy - a - h[:, None] * ab, axis=1))
    return best


def flat_panel(name, width, height, thick, paint, steps=6, bow=0.0, **kwargs):
    """A thin upright sheet in the XY plane, face to +Z, standing on y = 0."""
    surface = lambda s, t: np.stack([s, t, bow * np.cos(s / width * np.pi)], -1)
    return plate(name, surface, (-width / 2, width / 2), (0, height), steps, steps, thick, lip=.004, edge=.001, paint=paint, bones={}, inside=(0, height / 2, -1.0), **kwargs)


def slate():
    """Naani's slate, 34 by 25 cm: Good news, it says along the top. Under that: look harder. A stub of chalk lies before it."""
    from props.diskos import lathe

    s = Sculpt()
    for lo, hi in (((-.170, 0), (.170, .022)), ((-.170, .228), (.170, .250)), ((-.170, 0), (-.148, .250)), ((.148, 0), (.170, .250))):
        c = np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, 0])
        s.add(box(c, ((hi[0] - lo[0]) / 2, (hi[1] - lo[1]) / 2, .009), None, .004), .001)
    board = flat_panel("board", .302, .212, .003, "board", density=3.0)
    board.verts = board.verts + (0, .019, .001)
    chalk = lathe("chalk", [(.0005, -.021), (.0048, -.020), (.0052, .016), (.0030, .021), (.0005, .0215)], "chalk", 10, axis="x")
    chalk.verts = quat.rotate(quat.euler(y=24), chalk.verts) + (.085, .0052, .045)
    chalk.normals = quat.rotate(quat.euler(y=24), chalk.normals)
    lines = handwriting("Good news", -.128, .176, .0125, 3) + handwriting("look harder", -.128, .088, .0155, 5)

    def dark(t):
        xy = t.p[:, :2]
        wear = fbm(t.p, .06, 4, seed=1)
        t.color = np.tile((.026, .028, .031), (len(xy), 1)) * (1 + .4 * wear)[:, None]
        old = smoothstep(.0, .6, fbm(t.p * (.4, 1, 1), .05, 3, seed=2))
        t.color = mix(t.color, (.105, .105, .102), .45 * old)
        d = near_strokes(xy + .0006 * np.stack([fbm(t.p, .004, 2, seed=8), fbm(t.p, .004, 2, seed=9)], 1), lines)
        grain = .55 + .75 * fbm(t.p, .0014, 2, seed=4)
        ink = smoothstep(.0021, .0010, d) * np.clip(grain + .35, 0, 1)
        # Under the words: a ruled line, and rubbed-out counting.
        rule = np.exp(-((xy[:, 1] - .150 - .0015 * np.sin(xy[:, 0] * 30)) / .0009) ** 2) * (np.abs(xy[:, 0] + .02) < .108) * np.clip(grain, 0, 1)
        t.color = mix(t.color, (.70, .69, .65), np.clip(np.maximum(ink, .7 * rule), 0, 1) * (t.p[:, 2] > 0))
        t.height += .0002 * ink
        t.rough[:] = .78

    def frame(t):
        grain = fbm(np.stack([t.p[:, 0] * 6, t.p[:, 1] * 6, t.p[:, 2]], 1), .05, 4, seed=11)
        t.color = np.tile((.155, .105, .062), (len(t.p), 1)) * (1 + .5 * grain)[:, None]
        t.color = mix(t.color, (.26, .19, .125), .6 * np.clip(t.edge, 0, 1))
        t.height += .0004 * grain
        t.rough[:] = .7

    def chalk_(t):
        t.color, t.rough[:] = np.tile((.66, .65, .61), (len(t.p), 1)), .95

    return [sculpted("frame", s, "frame", 700, .004), board, chalk], {"board": dark, "frame": frame, "chalk": chalk_}, dict(size=1024, metallic=0.0)


def sun_drawing():
    """What children who had never seen it painted when they were told: the sun, with a face. A sheet 42 by 34 cm, curling at its corners."""
    sheet = flat_panel("sheet", .42, .34, .0012, "paint", steps=9, bow=.012, density=2.0)
    rng = np.random.default_rng(14)
    rays = []
    for k in range(13):
        a = 2 * np.pi * k / 13 + rng.normal(0, .09)
        d = np.array([np.sin(a), np.cos(a)])
        start, end = .085 + rng.uniform(0, .010), .125 + rng.uniform(-.008, .026)
        rays.append(np.stack([d * start, d * (start + end) / 2 + rng.normal(0, .003, 2), d * end]) + (0, .178))
    ring = np.stack([np.sin(np.linspace(0, 6.45, 26)) * (.066 + rng.normal(0, .0016, 26)), .178 + np.cos(np.linspace(0, 6.45, 26)) * (.064 + rng.normal(0, .0016, 26))], 1)
    smile = [np.array([(-.030, .165), (-.014, .150), (.006, .147), (.026, .156), (.034, .168)])]
    eyes = [np.array([(-.022, .200), (-.021, .190)]), np.array([(.021, .203), (.022, .192)])]
    people = []
    for x, h in ((-.150, .050), (-.118, .066), (-.092, .040), (.112, .058), (.145, .044)):
        people += [np.array([(x, .030 + h * .35), (x + .001, .030 + h)]), np.array([(x - .010, .030), (x, .030 + h * .35), (x + .010, .030)]), np.array([(x - .016, .030 + h * 1.15), (x, .030 + h * .78), (x + .015, .030 + h * 1.18)])]

    def paint(t):
        xy, front = t.p[:, :2] + .0010 * np.stack([fbm(t.p, .02, 2, seed=1), fbm(t.p, .02, 2, seed=2)], 1), t.n[:, 2] > 0
        paper = np.tile((.36, .335, .285), (len(xy), 1)) * (1 + .10 * fbm(t.p, .05, 4, seed=3) + .05 * fbm(t.p, .003, 2, seed=4))[:, None]
        edge = np.minimum(np.minimum(.21 - np.abs(t.p[:, 0]), t.p[:, 1]), .34 - t.p[:, 1])
        paper = mix(paper, (.13, .105, .080), .6 * smoothstep(.030, .0, edge + .012 * fbm(t.p, .03, 3, seed=5)))
        brush = .72 + .28 * np.sin((xy[:, 0] * .8 + xy[:, 1] * .6) / .0016 + 3 * fbm(t.p, .02, 2, seed=6))
        r = np.linalg.norm(xy - (0, .178), axis=1)
        fill = smoothstep(.068, .064, r + .004 * fbm(t.p, .02, 2, seed=7))
        yellow = np.array((.72, .47, .035))
        color = mix(paper, yellow * (.85 + .15 * brush)[:, None], fill * (.80 + .20 * brush) * front)
        color = mix(color, yellow, smoothstep(.0068, .0048, near_strokes(xy, rays)) * brush * front)
        color = mix(color, (.62, .28, .02), smoothstep(.0036, .0022, near_strokes(xy, [ring])) * front)
        color = mix(color, (.055, .035, .025), smoothstep(.0034, .0020, near_strokes(xy, smile + eyes)) * front)
        color = mix(color, (.05, .075, .11), smoothstep(.0030, .0018, near_strokes(xy, people)) * brush * front)
        t.color, t.rough[:] = color, .92
        t.height += .00035 * fill * brush * front

    return [sheet], {"paint": paint}, dict(size=1024, metallic=0.0, double_sided=True)


def stone_of_cities():
    """A leaning slab, 2.3 m: houses going along a great road, and a low sun ahead of them that they will not catch."""
    s = Sculpt()
    s.add(box((0, 1.10, 0), (.82, 1.22, .155), None, .05))
    s.keep(half_space((.62, 2.02, 0), (.62, .78, .05)), .02)
    s.keep(half_space((-.78, 1.95, 0), (-.85, .50, -.1)), .02)
    s.add(ellipsoid((.05, -.02, .02), (1.05, .20, .50)), .10)
    s.displace(lambda p: .020 * fbm(p, .35, 4, seed=1) * (1 - ramp(p[..., 2], .09, .14)) + .004 * fbm(p, .05, 3, seed=2) + .030 * relief(p[..., 0], p[..., 1]) * ramp(p[..., 2], .10, .145))

    def rock(t):
        fine, big = fbm(t.p, .02, 4, seed=3), fbm(t.p, .30, 4, seed=4)
        t.color = np.tile((.105, .098, .092), (len(t.p), 1)) * (1 + .35 * big + .3 * fine)[:, None]
        t.color = mix(t.color, (.21, .20, .185), .7 * np.clip(t.edge * (1 + fine), 0, 1) + .25 * smoothstep(.2, .6, t.n[:, 1]))
        t.color *= (1 - .65 * t.cavity)[:, None]
        moss = smoothstep(.20, .55, fbm(t.p, .14, 4, seed=5) + .5 * smoothstep(.9, .1, t.p[:, 1]))
        t.color = mix(t.color, (.040, .046, .034), .6 * moss)
        t.height += .0022 * fine
        t.rough[:] = .9

    return [sculpted("slab", s, "rock", 7000, .014)], {"rock": rock}, dict(size=2048, metallic=0.0, cavity=.03)


def relief(x, y):
    """Height 0..1 of the carving on the slab's face."""
    out = np.zeros(np.shape(x))
    panel = smoothstep(.70, .67, np.abs(x)) * smoothstep(.34, .37, y) * smoothstep(2.02, 1.99, y)
    # The road runs from lower left to the sun, narrowing.
    k = np.clip((x + .66) / 1.10, 0, 1)
    middle, half = .56 + .62 * k, .150 * (1 - k) + .022
    road = smoothstep(half, half - .012, np.abs(y - middle))
    ruts = np.exp(-((np.abs(y - middle) - half * .55) / .008) ** 2)
    out = np.maximum(out, .30 * road - .22 * ruts * road)
    # Houses on runners, smaller and smaller, all leaning forward.
    for i in range(7):
        k0 = i / 7
        size = .30 * (1 - k0) ** 1.15 + .035
        cx, base = -.52 + .96 * k0, .60 + .62 * k0 + .02
        u, v = (x - cx - .16 * (y - base)) / size, (y - base) / size
        wall = np.minimum(.40 - np.abs(u), np.minimum(v, .72 - v))
        roof = np.minimum(1.18 - v - 1.05 * np.abs(u), v - .70)
        shape = smoothstep(0, .05, np.maximum(wall, roof))
        windows = smoothstep(.0, .03, .055 - np.maximum(np.abs(np.abs(u) - .18), np.abs(v - .42)))
        runner = smoothstep(.05, .0, np.abs(v + .03)) * (np.abs(u) < .52)
        out = np.maximum(out, np.maximum(shape * (1 - .8 * windows), .7 * runner))
    # The sun, low, half behind the road's end, with long rays.
    r, a = np.hypot(x - .47, y - 1.30), np.arctan2(y - 1.30, x - .47)
    sun = smoothstep(.150, .142, r) * (y > 1.21)
    rays = smoothstep(.25, .55, np.cos(a * 15)) * smoothstep(.17, .185, r) * smoothstep(.62, .34, r) * (y > 1.24)
    out = np.maximum(out, np.maximum(sun, .55 * rays))
    # A border, and under everything a row of small night-shapes following.
    frame = np.exp(-((np.maximum(np.abs(x) - .70, np.maximum(.33 - y, y - 2.03))) / .014) ** 2)
    tail = smoothstep(0, .02, .035 + .022 * np.sin(x * 38) - np.abs(y - .43)) * (np.abs(x) < .62)
    return np.maximum(np.maximum(out * panel, .8 * frame), .45 * tail * panel)


def bier_garment():
    """The white garment laid over her on the Last Road, sewn all over with yellow flowers. It lies on y = 0.455, the top of the bier, over the pose `lie`."""
    from lib.cloth import Drape, drape

    body = Sculpt()
    top = .455
    body.add(ellipsoid((0, top + .06, .52), (.155, .10, .20)))
    body.add(loft([(0, top + .07, .42), (0, top + .08, .20), (0, top + .06, -.05), (0, top + .05, -.45), (0, top + .06, -.92)], [.19, .165, .175, .13, .10], [.095, .09, .075, .06, .09], up=(0, 1, 0)), .05)
    bed = Sculpt().add(box((0, top - .06, 0), (.40, .06, 1.08), None, .03))
    nu, nv = 64, 96
    u, v = np.meshgrid(np.linspace(-.50, .50, nu), np.linspace(.40, -1.24, nv), indexing="ij")
    start = np.stack([u, np.full_like(u, top + .185), v], -1)
    pinned = np.zeros((nu, nv), bool)
    pinned[27:-27, 0] = True
    settled = drape(start, pinned, [reduce(*body.mesh(.014), 2200), reduce(*bed.mesh(.014), 900)], frames=60, mass=.35, stiffness=16, bend=.8, thickness=.008, friction=12)
    sheet = Drape(settled, .7)
    up = float(np.sum(sheet.normal(np.array([.5]), np.array([.5]))[0] * (0, 1, 0))) < 0
    part = sheet.sheet("garment", 34, 50, .004, "linen", flip=up)
    rng = np.random.default_rng(6)
    spots = []
    while len(spots) < 150:
        q = rng.uniform((0, 0), (1.0, 1.64))
        if all(np.hypot(*(q - o)) > .068 for o in spots):
            spots.append(q)
    spots = np.array(spots)

    def linen(t):
        keep = t.st
        t.st = np.stack([t.st[:, 0] * 1.0, t.st[:, 1] * 1.64], 1)
        cloth(t, (.60, .59, .55), weave=.0011, seed=3, coarse=.6, faded=(.70, .69, .65))
        from scipy.spatial import cKDTree

        d, i = cKDTree(spots).query(t.st)
        rel = t.st - spots[i]
        a = np.arctan2(rel[:, 1], rel[:, 0]) + i * 1.7
        petal = d / (.0205 * (.72 + .28 * np.abs(np.cos(a * 3.5))) * (.8 + .4 * ((i * 37) % 10) / 10))
        on = smoothstep(1.0, .86, petal) * (keep[:, 2] < .5)
        t.color = mix(t.color, np.array((.78, .50, .035)) * (.70 + .30 * np.clip(petal, 0, 1))[:, None], on)
        t.color = mix(t.color, (.36, .15, .012), smoothstep(.34, .22, petal) * on)
        stem = np.exp(-((rel[:, 0] * .6 + rel[:, 1] * .8) / .0011) ** 2) * (d > .018) * (d < .032) * (rel[:, 0] * .8 - rel[:, 1] * .6 > 0) * (keep[:, 2] < .5)
        t.color = mix(t.color, (.16, .20, .07), .8 * stem)
        t.height += .0012 * on
        t.st = keep

    return [part], {"linen": linen}, dict(size=2048, metallic=0.0, double_sided=True)


THINGS = {f.__name__: f for f in (fire_hole, scrip, cloak_bundle, stone_throwable, slate, sun_drawing, stone_of_cities, bier_garment)}
