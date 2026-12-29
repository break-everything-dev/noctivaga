"""Rooms and gates of the two Redoubts, from the shared kit. Metres, floor at y = 0.

The style is one idea repeated: walls that lean inwards like the Pyramid, ribs
that carry them, and rows of narrow slits with light behind.
"""

from __future__ import annotations

import numpy as np

from lib import quat

RIB = [(-.5, 0), (-.5, .55), (-.30, .85), (.30, .85), (.5, .55), (.5, 0)]


def rib(width, depth):
    """Section of a pilaster: a flat-nosed ridge standing `depth` proud."""
    return [(x * width, y / .85 * depth) for x, y in RIB]


def slit_row(k, start, step, count, up, face, wide=.10, high=.9, depth=.16, material="slit"):
    """Embrasures: a hooded recess with a light in it. face: outward normal of the wall."""
    face, up = quat.normalize(np.asarray(face, float)), quat.normalize(np.asarray(up, float))
    side = quat.normalize(np.cross(up, face))
    for i in range(count):
        c = np.asarray(start, float) + np.asarray(step, float) * i
        a, b = side * wide / 2, up * high / 2
        k.quad([c - a - b + face * .012, c + a - b + face * .012, c + a + b + face * .012, c - a + b + face * .012], material)
        frame = quat.from_matrix(np.stack([side, up, face], -1))
        k_pos, k_rot = k._pos, k._rot
        k.at(k_pos + quat.rotate(k_rot, c), quat.mul(k_rot, frame))
        t = .055
        for lo, hi in (((-wide / 2 - t, -high / 2 - t, 0), (-wide / 2, high / 2 + t, depth)), ((wide / 2, -high / 2 - t, 0), (wide / 2 + t, high / 2 + t, depth)),
                       ((-wide / 2, high / 2, 0), (wide / 2, high / 2 + t, depth * 1.35)), ((-wide / 2, -high / 2 - t, 0), (wide / 2, -high / 2, depth * .7))):
            k.box(lo, hi, "plate", .012, skip="z")
        k.at(k_pos, k_rot)


# -- the Tower of Observation -----------------------------------------------

def tower_room(k):
    """Round, 18 m across, under a ribbed dome: sixteen embrasures look out on the Land. The dais in the middle carries the spy_glass prop."""
    sides, r, wall = 16, 9.0, 4.6
    step = 360 / sides
    half = np.tan(np.radians(step / 2))
    # Riveted plate, seen from above, with two rings of brass let into it.
    rise = quat.axis_angle((1, 0, 0), np.array(-90.0))
    around = np.radians(np.arange(32) * 360 / 32)
    k.prism(np.stack([np.cos(around), np.sin(around)], 1) * (r + .6), .06, "floor", .01, frame=(np.array([0, -.06, 0]), rise))
    k.lathe([(3.72, 0), (3.62, .012), (3.5, .012), (3.4, 0)], "brass", 48, facet=False)
    k.lathe([(7.30, 0), (7.24, .012), (7.16, .012), (7.1, 0)], "brass", 48)
    for ring, count in ((3.86, 48), (7.44, 80)):
        for a in np.radians(np.arange(count) * 360 / count):
            k.lathe([(.024, 0), (.018, .010), (.0005, .013)], "brass", 6, origin=(ring * np.sin(a), 0, ring * np.cos(a)))
    # Where the watch has always walked: planks from the door and round the Glass, hollow with age.
    walk = 24
    for i in range(walk):
        k.at((0, 0, 0), yaw=i * 360 / walk)
        wide = np.tan(np.radians(180 / walk)) - .001
        k.prism([(-wide * 2.56, -2.56), (wide * 2.56, -2.56), (wide * 3.38, -3.38), (-wide * 3.38, -3.38)], .008, "wood_old", .003, frame=(np.zeros(3), rise))
    for i in range(18):
        k.at((0, 0, 3.80 + i * .285))
        k.box((-.78, 0, .003), (.78, .012 + .003 * (i % 3), .282), "wood_old", .004, skip="y")
    k.at()
    # Dais: three shallow steps with a lit riser under the last.
    k.lathe([(2.55, 0), (2.55, .13), (2.52, .16), (2.12, .16), (2.12, .29), (2.09, .32), (1.70, .32)], "plate", 32, sharp=20)
    k.lathe([(1.70, .32), (1.70, .37)], "slit", 32)
    k.lathe([(1.74, .37), (1.74, .45), (1.71, .48), (1.60, .48), (1.58, .47), (.0005, .47)], "plate", 32, sharp=20)
    for i in range(sides):
        a = i * step
        # Local frame: +Z looks inwards from the wall.
        k.at((np.sin(np.radians(a)) * r, 0, np.cos(np.radians(a)) * r), yaw=a + 180)
        w, door = r * half, i == 0
        if door:
            k.box((-w, 3.05, -.5), (w, wall, 0), "metal", .03)
            for x0, x1 in ((-w, -1.05), (1.05, w)):
                k.box((x0, 0, -.5), (x1, 3.05, 0), "metal", .03)
            k.box((-1.05, 0, -.42), (-.012, 3.0, -.30), "plate", .02).box((.012, 0, -.42), (1.05, 3.0, -.30), "plate", .02)
            for y in (.5, 1.25, 2.0, 2.7):
                k.box((-1.0, y - .05, -.31), (-.04, y + .05, -.26), "brass", .012).box((.04, y - .05, -.31), (1.0, y + .05, -.26), "brass", .012)
            k.box((-1.25, 0, -.06), (-1.05, 3.15, .12), "plate", .03).box((1.05, 0, -.06), (1.25, 3.15, .12), "plate", .03).box((-1.25, 3.0, -.06), (1.25, 3.25, .16), "plate", .03)
        else:
            # The embrasure: a tall splayed opening, 0.7 m wide at the glass.
            o, sill, head = .62, 1.02, 3.35
            k.box((-w, 0, -.55), (w, sill, 0), "metal", .03).box((-w, head, -.55), (w, wall, 0), "metal", .03)
            k.box((-w, sill, -.55), (-o - .22, head, 0), "metal", .03).box((o + .22, sill, -.55), (w, head, 0), "metal", .03)
            for s in (-1, 1):
                k.prism([(s * (o + .22), 0), (s * o * .62, -.95), (s * (o + .22), -.95)][:: int(s)], head - sill, "plate", .01,
                        frame=(np.array([0, sill, 0]), quat.axis_angle((1, 0, 0), np.array(-90.0))))
            k.box((-o - .22, sill - .10, -.95), (o + .22, sill, .16), "plate", .025)
            k.box((-o * .62, head - .02, -.95), (o * .62, head + .10, -.02), "plate", .02)
            k.box((-.022, sill, -.93), (.022, head, -.88), "brass", .006)
            for y in (sill + .78, sill + 1.56):
                k.box((-o * .62, y - .018, -.93), (o * .62, y + .018, -.88), "brass", .006)
            # A reading desk below, with a slot of light over its scale.
            if i % 2:
                k.prism([(0, .0), (.62, .0), (.62, .78), (.0, 1.0)], w * 1.36, "plate", .02, frame=(np.array([w * .68, 0, 0]), quat.euler(y=-90)))
                top = lambda x, d: np.array([x, 1.0 - d * .355 + .012, d])
                k.quad([top(-w * .55, .50), top(w * .55, .50), top(w * .55, .46), top(-w * .55, .46)], "slit")
                for j in range(5):
                    x = (j - 2) * w * .25
                    k.lathe([(.060, 0), (.060, .022), (.052, .030), (.050, .018), (.0005, .018)], "brass", 14, origin=top(x, .27), axis=(0, .942, .335))
        # Rib between the bays, running on into the dome.
        k.at((0, 0, 0), yaw=a + step / 2)
        out = r / np.cos(np.radians(step / 2))
        k.sweep(rib(.62, .46), [(0, 0, out), (0, wall, out)], "plate", up=(0, 0, -1))
        k.box((-.40, 0, out - .60), (.40, .35, out + .05), "plate", .04).box((-.40, wall - .22, out - .58), (.40, wall + .08, out + .05), "brass", .03)
        arc = [(0, wall + 4.6 * np.sin(q), out * np.cos(q) * .985 + .12) for q in np.linspace(0, 1.28, 9)]
        k.sweep(rib(.52, .36), arc, "plate", up=(0, -.4, -1), scale=np.linspace(1, .62, 9))
        # Dome panels between the ribs.
        k.at((0, 0, 0), yaw=a)
        prev = None
        for q in np.linspace(0, 1.28, 9):
            y, z = wall + 4.6 * np.sin(q), r * np.cos(q)
            row = (np.array([-z * half, y, z]), np.array([z * half, y, z]))
            if prev is not None:
                k.quad([prev[1], prev[0], row[0], row[1]], "metal")
            prev = row
        for q in (.30, .62):
            y, z = wall + 4.6 * np.sin(q), r * np.cos(q)
            n = np.array([0, -np.sin(q), -np.cos(q)])
            slit_row(k, (0, y, z), (0, 0, 0), 1, (0, np.cos(q), -np.sin(q)), n, .07, .62, .10)
    k.at()
    # The eye of the dome: here the Final Light has its foot.
    top = wall + 4.6 * np.sin(1.28)
    k.lathe([(2.75, top - .05), (2.75, top - .30), (2.45, top - .42), (2.30, top - .30), (2.30, top + .9)], "brass", 32, sharp=20)
    k.lathe([(2.30, top + .9), (1.15, top + .9)], "plate", 32)
    k.lathe([(1.15, top + .9), (1.05, top + .55), (.60, top + .18), (.0005, top + .05)], "glass", 32)
    k.lathe([(.82, top + .62), (.45, top + .34), (.0005, top + .24)], "lamp", 24)
    # A rail round the dais, open towards the door.
    for i in range(2, 15):
        q = np.radians(i * 22.5)
        k.lathe([(.028, .47), (.028, 1.02), (.020, 1.04)], "brass", 8, origin=(np.sin(q) * 1.52, 0, np.cos(q) * 1.52))
    ring = [(np.sin(q) * 1.52, 1.05, np.cos(q) * 1.52) for q in np.radians(np.linspace(45, 315, 37))]
    k.sweep([(-.022, -.018), (.022, -.018), (.022, .018), (-.022, .018)], ring, "brass")


# -- the Great Gate -----------------------------------------------------------

def leaf(k, sign, width=15.0, height=38.0):
    """One leaf, hung at x = sign * width, 2.2 m thick; its free edge steps to interlock with the other."""
    x0, x1 = sorted((sign * width, sign * .0))
    k.box((x0, .15, -1.1), (x1, height, 1.1), "metal", .12)
    for z, face in ((1.1, 1), (-1.1, -1)):
        # Long triangles that climb to the meeting line: closed, the two leaves draw the Pyramid.
        for j, (a, w) in enumerate(((.0, .9), (.22, .7), (.44, .55))):
            foot, head = np.array([sign * width * (.94 - a), .8, z]), np.array([sign * .55, height * (.97 - a * .9), z])
            k.sweep([(-w, 0), (-w * .6, .55 * face), (w * .6, .55 * face), (w, 0)][::face], [foot, head], "plate", up=(0, 0, 1))
        for y in np.arange(3.0, height - 1, 5.2):
            k.box((x0 + .3, y - .35, z - .02 if face > 0 else z - .32), (x1 - .3, y + .35, z + .32 if face > 0 else z + .02), "plate", .06)
            k.bolts([(sign * q, y, z + .32 * face) for q in np.arange(1.0, width - .5, 1.75)], (0, 0, face), .13, "plate", 6)
        slit_row(k, (sign * 1.9, 5.7, z), (0, 5.2, 0), 6, (0, 1, 0), (0, 0, face), .16, 1.7, .32)
    k.box((sign * .02, .15, -.45), (sign * 1.0, height, .45), "brass", .05)


def great_gate(k, height=40.0, width=15.0):
    """The Great Gate: 40 m to the lintel, two leaves (leaf_l, leaf_r) that swing about Y. Closed at rest; +Z is the Night Land."""
    for s in (-1, 1):
        k.box((s * width, 0, -3.2), (s * (width + 6), height + 6, 3.2), "metal", .2)
        for z, face in ((3.2, 1), (-3.2, -1)):
            for x in (1.2, 3.0, 4.8):
                k.sweep(rib(1.1, .9), [(s * (width + x), 0, z), (s * (width + x), height + 6, z)][::face], "plate", up=(0, 0, face))
            slit_row(k, (s * (width + 2.1), 4, z), (0, 4.0, 0), 10, (0, 1, 0), (0, 0, face), .14, 1.5, .30)
            slit_row(k, (s * (width + 3.9), 6, z), (0, 4.0, 0), 9, (0, 1, 0), (0, 0, face), .14, 1.5, .30)
            k.box((s * width, 0, z - .5 * (face < 0)), (s * (width + 6.4), 2.4, z + 1.5 * face), "plate", .15)
        for y in (3.0, 13.5, 24.0, 34.5):
            k.lathe([(.9, y - 1.4), (1.05, y - 1.3), (1.05, y + 1.3), (.9, y + 1.4), (.3, y + 1.5)], "brass", 20, origin=(s * width, 0, 1.6))
    k.box((-width - 6, height, -3.2), (width + 6, height + 6, 3.2), "metal", .2)
    for z, face in ((3.2, 1), (-3.2, -1)):
        # The lintel: three courses, each standing out over the one below, and one long row of lights.
        for y, tall, out, side in ((.1, 1.0, .55, 15.6), (2.9, 1.1, 1.0, 18.5), (4.9, 1.1, 1.5, 21.6)):
            k.box((-side, height + y, z), (side, height + y + tall, z + out * face), "plate", .12)
        slit_row(k, (-14.4, height + 2.0, z), (1.2, 0, 0), 25, (0, 1, 0), (0, 0, face), .22, .95, .30)
    k.box((-width, -.3, -3.6), (width, .14, 3.6), "floor", .05)
    for sign, name in ((1, "leaf_l"), (-1, "leaf_r")):
        k.begin(name, (sign * width, 0, 0))
        leaf(k, sign, width, height - .4)
        k.end()


def gate_hall(k, length=72.0, width=34.0, height=42.0):
    """One bay-ribbed nave of the Great Causeway, open at both ends. It runs along Z from 0 to 72; the great_gate stands at z = 0."""
    bay, bays = 12.0, int(length / 12)
    lean = 4.5
    for s in (-1, 1):
        w = s * width / 2
        k.quad([(0, 0, 0), (w, 0, 0), (w, 0, length), (0, 0, length)][:: -s], "floor")
        tilt = quat.normalize(np.array([-s * height, lean, 0]))
        up = quat.normalize(np.array([-s * lean, height, 0]))
        at = lambda y, z: np.array([w - s * lean * y / height, y, z])
        for b in range(bays):
            z0 = b * bay
            for y0, y1 in ((0, 14), (14, 28), (28, height)):
                c = [at(y0, z0), at(y0, z0 + bay), at(y1, z0 + bay), at(y1, z0)]
                k.quad(c if s > 0 else c[::-1], "metal")
            # Pilasters lean with the wall and cross the roof as ribs.
            z = z0 + bay / 2
            k.sweep(rib(2.0, 1.7), [at(0, z), at(height, z)], "plate", up=tilt)
            k.box(at(0, z) + (-2.3 if s > 0 else 0, 0, -1.5), at(0, z) + (0 if s > 0 else 2.3, 2.2, 1.5), "plate", .12)
            for y in (12.5, 26.5):
                p = at(y, z)
                k.box(p + (-2.1 if s > 0 else -.1, -.35, -1.25), p + (.1 if s > 0 else 2.1, .35, 1.25), "brass", .06)
            for d in (-1, 1):
                for row, (y, n) in enumerate(((5.2, 3), (16.8, 3), (30.2, 3))):
                    slit_row(k, at(y, z + d * 2.2), (0, 0, d * 1.25), n, up, tilt, .16, 2.0 + row * .5, .26)
            k.box((min(w, w - s * 1.1), 0, z0), (max(w, w - s * 1.1), .55, z0 + bay), "plate", .06)
            # Walkways on brackets where the Full Watch stands.
            y = 13.8
            p = at(y, z0)
            k.box((min(p[0], p[0] - s * 1.9), y - .25, z0), (max(p[0], p[0] - s * 1.9), y, z0 + bay), "plate", .04)
            k.box((min(p[0] - s * 1.8, p[0] - s * 1.9), y, z0), (max(p[0] - s * 1.8, p[0] - s * 1.9), y + .07, z0 + bay), "brass", .02)
            for i in range(8):
                k.lathe([(.035, y), (.035, y + 1.05)], "brass", 6, origin=(p[0] - s * 1.85, 0, z0 + (i + .5) * bay / 8))
            k.box((min(p[0] - s * 1.82, p[0] - s * 1.88), y + 1.03, z0), (max(p[0] - s * 1.82, p[0] - s * 1.88), y + 1.10, z0 + bay), "brass", .015)
    inner = width / 2 - lean
    for b in range(bays):
        z0 = b * bay
        for s in (-1, 1):
            c = [(s * inner, height, z0), (s * inner, height, z0 + bay), (0, height + 7, z0 + bay), (0, height + 7, z0)]
            k.quad(c if s > 0 else c[::-1], "metal")
        z = z0 + bay / 2
        k.sweep(rib(2.0, 1.5), [(-inner, height, z), (0, height + 7, z), (inner, height, z)], "plate", up=(0, -1, 0))
        # Hanging lamps, dimmed when the Gate is opened.
        k.lathe([(.05, height + 6), (.05, 27.0)], "plate", 6, origin=(0, 0, z))
        k.lathe([(.9, 27.0), (1.5, 26.2), (1.5, 25.9), (1.2, 25.7)], "brass", 16, origin=(0, 0, z), facet=True)
        k.lathe([(1.18, 25.72), (.9, 25.1), (.0005, 24.9)], "lamp", 16, origin=(0, 0, z), facet=True)
    # Two rails in the floor mark the way of an army.
    for x in (-5.5, 5.5):
        k.box((x - .22, -.01, 0), (x + .22, .02, length), "brass", .008)


def lift(k):
    """An open lift stage, 5 m square, with a cage of ribs; the lever turns about X (node lever)."""
    k.box((-2.5, -.45, -2.5), (2.5, 0, 2.5), "floor", .04)
    k.box((-2.62, -.62, -2.62), (2.62, -.40, 2.62), "plate", .06)
    k.quad([(-2.45, -.52, 2.63), (2.45, -.52, 2.63), (2.45, -.47, 2.63), (-2.45, -.47, 2.63)], "slit").quad([(2.45, -.52, -2.63), (-2.45, -.52, -2.63), (-2.45, -.47, -2.63), (2.45, -.47, -2.63)], "slit")
    for sx in (-1, 1):
        for sz in (-1, 1):
            path = [(sx * 2.3, 0, sz * 2.3), (sx * 2.3, 2.6, sz * 2.3), (sx * 1.7, 3.8, sz * 1.7), (sx * .5, 4.5, sz * .5)]
            k.sweep([(-.10, -.10), (.10, -.10), (.10, .10), (-.10, .10)], path, "plate", up=(sx, 0, -sz))
        for y in (.35, .72, 1.08):
            k.box((sx * 2.3 - .025, y - .03, -2.2), (sx * 2.3 + .025, y + .03, 2.2), "brass", .01)
        k.box((-2.2, 1.05, -2.325), (2.2, 1.11, -2.275), "brass", .01).box((-2.2, .69, -2.325), (2.2, .75, -2.275), "brass", .01).box((-2.2, .32, -2.325), (2.2, .38, -2.275), "brass", .01)
    k.lathe([(.75, 4.35), (.75, 4.75), (.5, 5.0), (.18, 5.05), (.18, 9.0)], "brass", 16, facet=True)
    k.lathe([(.72, 4.36), (.4, 4.22), (.0005, 4.18)], "lamp", 16, facet=True)
    k.box((1.55, 0, -.35), (2.05, 1.0, .35), "plate", .04).prism([(0, 0), (.70, 0), (.70, .10), (0, .34)], .5, "plate", .02, frame=(np.array([2.05, 1.0, .35]), quat.euler(y=180)))
    k.begin("lever", (1.80, 1.12, 0))
    k.lathe([(.022, 0), (.018, .62)], "brass", 8, origin=(1.80, 1.12, 0)).lathe([(.03, .60), (.055, .66), (.055, .72), (.03, .77), (.0005, .78)], "ivory", 12, origin=(1.80, 1.12, 0))
    k.end()


# -- the Lesser Redoubt -------------------------------------------------------

def door_lesser(k):
    """The gate of the dark Pyramid, 7 m high, one leaf thrown open and bent, one gone. Same makers, long ago; no light left in it."""
    for s in (-1, 1):
        k.box((s * 2.6, 0, -1.0), (s * 4.8, 8.4, 1.0), "metal", .08)
        k.sweep(rib(.7, .5), [(s * 3.7, 0, 1.0), (s * 3.7, 8.4, 1.0)], "plate", up=(0, 0, 1))
        slit_row(k, (s * 2.95, 1.6, 1.0), (0, 1.5, 0), 4, (0, 1, 0), (0, 0, 1), .10, .80, .16, "dark")
        slit_row(k, (s * 4.45, 1.6, 1.0), (0, 1.5, 0), 4, (0, 1, 0), (0, 0, 1), .10, .80, .16, "dark")
    k.box((-4.8, 7.0, -1.0), (4.8, 9.2, 1.0), "metal", .08)
    k.box((-2.9, 7.0, 1.0), (2.9, 7.3, 1.25), "plate", .05).box((-4.9, 8.3, 1.0), (4.9, 8.65, 1.45), "plate", .05)
    slit_row(k, (-2.4, 7.80, 1.0), (.8, 0, 0), 7, (0, 1, 0), (0, 0, 1), .14, .50, .16, "dark")
    k.box((-2.6, -.2, -1.2), (2.6, .06, 1.2), "floor", .03)
    # The leaf that is left, wrenched inwards on its lower hinge.
    k.begin("leaf", (-2.55, 0, -.2))
    k.at((-2.55, .05, -.2), quat.mul(quat.euler(y=68), quat.euler(x=4, z=-5)))
    k.box((0, 0, -.18), (2.5, 6.6, .18), "metal", .04)
    for y in (.9, 2.6, 4.3, 5.9):
        k.box((.1, y - .16, .16), (2.4, y + .16, .30), "plate", .03).bolts([(x, y, .30) for x in (.4, 1.0, 1.6, 2.2)], (0, 0, 1), .06, "plate")
    k.sweep([(-.22, 0), (-.13, .16), (.13, .16), (.22, 0)], [(.35, .3, .18), (2.3, 6.3, .18)], "plate", up=(0, 0, 1))
    k.at().end()
    # Torn plates where the other was.
    rng = np.random.default_rng(3)
    for y in (.8, 3.1, 5.4):
        k.at((2.55, y, -.2), quat.euler(*(rng.normal(0, 14, 3))))
        k.prism([(0, -.35), (-.55, -.22), (-.32, -.02), (-.72, .10), (-.28, .30), (0, .36)], .09, "plate", .012)
    k.at()


def ruin(kind):
    """Wreckage of the Lesser Redoubt, six kinds. The metal is the same as home."""
    def make(k):
        rng = np.random.default_rng(20 + kind)
        lean = lambda size: quat.euler(*(rng.normal(0, size, 3)))

        def slab(at, size, turn, material="metal", torn=True):
            w, h, t = size
            k.at(at, turn)
            if torn:
                edge = [(0, 0), (w, 0)] + [(w - rng.uniform(0, w * .18) * (i % 2), h * (i + 1) / 7) for i in range(6)] + [(w * (1 - (i + 1) / 6) , h - rng.uniform(0, h * .16) * (i % 2)) for i in range(5)] + [(0, h)]
                k.prism(edge, t, material, .025)
            else:
                k.box((0, 0, 0), (w, h, t), material, .03)
            k.at()

        def heap(centre, radius, count, big=.8):
            for _ in range(count):
                a, r = rng.uniform(0, 2 * np.pi), radius * np.sqrt(rng.uniform(0, 1))
                s = big * (1.15 - r / radius) * rng.uniform(.35, 1)
                y = (1 - r / radius) * radius * .42 * rng.uniform(.3, 1)
                k.at(np.asarray(centre) + (np.sin(a) * r, y, np.cos(a) * r), quat.euler(*rng.uniform(-180, 180, 3)))
                half = np.array([s * rng.uniform(.5, 1.2), s * rng.uniform(.12, .5), s * rng.uniform(.4, .9)]) / 2
                k.box(-half, half, "stone" if rng.random() < .45 else "metal", .03)
            k.at()

        if kind == 0:        # a wall panel fallen against its own rib
            k.sweep(rib(.8, .6), [(-2.2, -.2, 0), (-2.1, 3.2, -.1), (-1.5, 5.6, -.6)], "plate", up=(0, 0, 1))
            slab((-1.8, .1, .3), (3.4, 4.6, .22), quat.euler(x=-38, z=-12))
            heap((.6, 0, 1.4), 1.6, 16)
        elif kind == 1:      # three ribs of a roof, standing without it
            for i, (h, bend) in enumerate(((5.2, 1.5), (6.8, 2.6), (3.6, .7))):
                x = i * 2.4 - 2.4
                k.sweep(rib(.6, .45), [(x, -.3, 0), (x + .05, h * .6, .1), (x + .2, h * .88, bend * .55), (x + .35, h, bend * 1.25)], "plate", up=(0, 0, 1))
            heap((0, 0, 1.0), 2.4, 14, .7)
        elif kind == 2:      # a stair that goes nowhere
            for i in range(11):
                k.box((-1.3, i * .24, i * .34), (1.3, i * .24 + .22, i * .34 + .40), "floor", .02)
            for s in (-1, 1):
                k.sweep([(-.08, -.25), (.08, -.25), (.08, .16), (-.08, .16)], [(s * 1.36, -.1, -.2), (s * 1.36, 2.6, 3.72)], "plate")
            k.sweep([(-.025, -.025), (.025, -.025), (.025, .025), (-.025, .025)], [(-1.36, 1.0, .1), (-1.36, 2.7, 2.6), (-1.60, 3.0, 3.1), (-2.1, 2.7, 3.4)], "brass")
            heap((.4, 0, 4.4), 1.3, 14)
        elif kind == 3:      # a pillar broken over
            k.lathe([(1.05, 0), (1.05, .35), (.85, .5), (.72, .6), (.70, 2.7), (.62, 2.9), (.35, 2.75), (.0005, 2.82)], "metal", 12, facet=True)
            k.at((.9, .85, .7), quat.euler(x=82, y=28))
            k.lathe([(.0005, .05), (.45, .0), (.60, .08), (.70, .15), (.70, 3.9), (.85, 4.0), (1.05, 4.15), (1.05, 4.5), (.0005, 4.52)], "metal", 12, facet=True)
            k.at()
            heap((.7, 0, .8), 1.7, 15)
        elif kind == 4:      # a row of dead embrasures from some upper storey
            k.at((-2.6, -.4, 0), quat.euler(z=-9, x=-6))
            k.box((0, 0, -.5), (5.2, 2.7, 0), "metal", .05)
            slit_row(k, (.7, 1.45, 0), (.95, 0, 0), 5, (0, 1, 0), (0, 0, 1), .12, 1.1, .20, "dark")
            k.at((-2.6, -.4, 0), quat.euler(z=-9, x=-6)).box((-.1, 2.6, -.6), (5.3, 2.95, .18), "plate", .04).at()
            heap((.5, 0, 1.0), 1.9, 13)
        else:                # rubble, with one plate standing in it
            heap((0, 0, 0), 2.3, 34, 1.0)
            slab((-.7, .2, -.2), (1.5, 2.7, .16), lean(13))
        k.at()

    make.__doc__ = ruin.__doc__
    return make


def kiln(k):
    """A Giants' Kiln: 11 m of heaped stone with a mouth of fire on +Z and a chimney that never stops."""
    rng = np.random.default_rng(9)
    courses = [(0, 5.2), (1.3, 5.0), (2.6, 4.65), (3.9, 4.15), (5.2, 3.5), (6.5, 2.8), (7.8, 2.2), (9.1, 1.85), (10.4, 1.75)]
    for (y, r), (y2, r2) in zip(courses[:-1], courses[1:]):
        count = max(9, int(r * 4.4))
        for i in range(count):
            a = 360 / count * (i + .5 * (int(y / 1.3) % 2))
            turn = (a + 180) % 360 - 180
            if y < 3.8 and abs(turn) < np.degrees(1.75 / r):
                continue
            wide = 2 * np.pi * r / count
            k.at((np.sin(np.radians(a)) * r, y, np.cos(np.radians(a)) * r), quat.mul(quat.euler(y=a), quat.euler(*(rng.normal(0, 2.2, 3) - (np.degrees(np.arctan2(r - r2, 1.3)), 0, 0)))))
            k.box((-wide / 2 * .97, 0, -1.0), (wide / 2 * .97, 1.27, rng.uniform(-.02, .20)), "stone", .09)
    k.at()
    # Mouth: jambs, a lintel, iron door-lips, and the fire.
    for s in (-1, 1):
        k.box((s * 1.45, 0, 3.7), (s * 2.35, 3.9, 5.7), "stone", .14).box((s * 1.40, .1, 5.5), (s * 1.62, 3.7, 5.9), "plate", .04)
    k.box((-2.6, 3.7, 3.6), (2.6, 4.9, 5.75), "stone", .14).box((-1.7, 3.55, 5.5), (1.7, 3.80, 5.95), "plate", .04)
    k.quad([(-1.6, 0, 3.4), (1.6, 0, 3.4), (1.6, 3.9, 3.0), (-1.6, 3.9, 3.0)], "ember")
    k.box((-1.6, -.1, 3.0), (1.6, .22, 5.4), "stone", .08)
    for i in range(16):
        k.at((rng.uniform(-1.2, 1.2), .22, rng.uniform(3.6, 4.9)), quat.euler(*rng.uniform(-180, 180, 3)))
        s = rng.uniform(.12, .32)
        k.box((-s, -s * .7, -s * .8), (s, s * .7, s * .8), "ember" if i % 3 else "stone", .04)
    k.at().lathe([(1.55, 10.4), (1.75, 11.0), (1.45, 11.2), (1.25, 10.6), (1.25, 9.4)], "stone", 14, facet=True).lathe([(1.25, 9.9), (.0005, 9.9)], "ember", 14)
    # Slits higher up, where it shows through.
    for a in (50, 130, 180, 230, 310):
        q = np.radians(a)
        k.at((np.sin(q) * 4.32, 3.6, np.cos(q) * 4.32), yaw=a).quad([(-.10, -.55, .16), (.10, -.55, .16), (.10, .55, .02), (-.10, .55, .02)], "ember")
    k.at()
