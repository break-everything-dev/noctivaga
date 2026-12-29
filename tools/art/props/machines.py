"""Instruments and engines of the Redoubt, from the shared kit. Metres, floor at y = 0, fronts towards +Z."""

from __future__ import annotations

import numpy as np

from lib import quat

from .rooms import rib, slit_row

FLAT = np.array([0, 0, 0, 1.0])


def gear(k, origin, axis, radius, thick, teeth, material="brass"):
    """A toothed wheel with a lightened web."""
    k_pos, k_rot = k._pos, k._rot
    k.at(k_pos + quat.rotate(k_rot, np.asarray(origin, float)), quat.mul(k_rot, quat.between(np.array([0, 0, 1.0]), np.asarray(axis, float))))
    outline = []
    for i in range(teeth):
        for f, r in ((-.32, .90), (-.20, 1.0), (.20, 1.0), (.32, .90)):
            a = 2 * np.pi * (i + f) / teeth
            outline.append((np.cos(a) * radius * r, np.sin(a) * radius * r))
    k.prism(outline, thick, material, min(.004, thick * .2), frame=(np.array([0, 0, -thick / 2]), FLAT))
    k.lathe([(radius * .28, -thick * .9), (radius * .28, thick * .9), (radius * .2, thick * 1.1), (.0005, thick * 1.1)], "plate", 12, axis=(0, 0, 1))
    k.at(k_pos, k_rot)


def spy_glass(k):
    """The Great Spy-Glass, 3 m long. Turn `yoke` about Y and `tube` about X to look about; the eye-piece is at 1.55 m on -Z, the glass looks to +Z."""
    k.lathe([(.80, 0), (.80, .06), (.74, .10), (.62, .10), (.58, .16), (.40, .20), (.26, .34), (.21, .60), (.21, .74), (.27, .80), (.27, .86)], "plate", 24, sharp=25)
    k.lathe([(.625, .101), (.625, .118), (.60, .118)], "brass", 36)
    for i in range(6):
        a = np.radians(i * 60 + 30)
        k.at((np.sin(a) * .22, 0, np.cos(a) * .22), yaw=i * 60 + 30).prism([(0, .14), (.42, .14), (.40, .20), (.06, .62), (0, .62)], .05, "plate", .012, frame=(np.array([.025, 0, 0]), quat.euler(y=-90)))
    k.at()
    k.begin("yoke", (0, .86, 0))
    k.lathe([(.27, .87), (.33, .89), (.33, .96), (.27, .99), (.16, 1.0)], "brass", 32, sharp=25)
    gear(k, (0, .925, 0), (0, 1, 0), .375, .030, 48)
    for s in (-1, 1):
        path = [(s * .10, .98, 0), (s * .30, 1.06, 0), (s * .365, 1.24, 0), (s * .365, 1.70, 0)]
        k.sweep([(-.075, -.028), (.075, -.028), (.075, .028), (-.075, .028)], path, "plate", up=(s, .2, 0), scale=[1.2, 1.15, 1.0, .85])
        k.lathe([(.12, 0), (.12, .06), (.09, .085), (.05, .095), (.0005, .10)], "brass", 20, origin=(s * .335, 1.70, 0), axis=(s, 0, 0), sharp=25)
        # Hand-wheels: one lifts, one turns.
        k.lathe([(.018, 0), (.018, .16)], "brass", 8, origin=(s * .38, 1.30, -.02), axis=(s, 0, 0))
        ring = [(s * .53, 1.30 + .13 * np.cos(q), -.02 + .13 * np.sin(q)) for q in np.linspace(0, 2 * np.pi, 25)[:-1]]
        k.sweep([(-.011, -.011), (.011, -.011), (.011, .011), (-.011, .011)], ring, "brass", up=(1, 0, 0), closed=True)
        for q in np.radians([0, 60, 120]):
            d = np.array([0, np.cos(q), np.sin(q)]) * .125
            k.sweep([(-.006, -.006), (.006, -.006), (.006, .006), (-.006, .006)], [(s * .53, 1.30, -.02) - d, (s * .53, 1.30, -.02) + d], "brass", up=(1, 0, 0))
    k.begin("tube", (0, 1.70, 0), "yoke")
    o = (0, 1.70, 0)
    z = (0, 0, 1)
    k.lathe([(.0005, -1.02), (.10, -1.02), (.115, -1.0), (.115, -.90), (.15, -.86), (.15, -.40), (.165, -.38), (.165, -.30), (.15, -.28), (.17, .30), (.185, .32), (.185, .40), (.17, .42), (.215, 1.30),
             (.245, 1.33), (.245, 1.50), (.275, 1.54), (.275, 1.62), (.235, 1.62), (.225, 1.50)], "plate", 32, origin=o, axis=z, sharp=25)
    for at, r in ((-.88, .155), (-.34, .171), (.36, .191), (1.42, .251)):
        k.lathe([(r - .01, at - .022), (r, at - .018), (r, at + .018), (r - .01, at + .022)], "brass", 32, origin=o, axis=z)
    k.lathe([(.225, 1.50), (.16, 1.535), (.08, 1.555), (.0005, 1.562)], "glass", 32, origin=o, axis=z)
    k.lathe([(.062, -1.02), (.062, -1.16), (.078, -1.18), (.078, -1.24), (.060, -1.27), (.040, -1.27), (.036, -1.20)], "brass", 20, origin=o, axis=z, sharp=25).lathe([(.036, -1.21), (.0005, -1.205)], "glass", 16, origin=o, axis=z)
    # Finder, focusing rack, counterweight.
    f = (.0, 1.965, -.15)
    k.lathe([(.0005, -.42), (.030, -.42), (.034, -.40), (.034, .10), (.045, .14), (.045, .30), (.038, .30), (.036, .24)], "brass", 16, origin=f, axis=z, sharp=25).lathe([(.036, .25), (.0005, .26)], "glass", 14, origin=f, axis=z)
    for zz in (-.35, .05):
        k.box((-.020, 1.86, zz - .15 - .012), (.020, 1.94, zz - .15 + .012), "brass", .005)
    k.box((-.022, 1.50, -.82), (.022, 1.565, -.42), "brass", .006)
    for i in range(18):
        k.box((-.015, 1.492, -.81 + i * .0212), (.015, 1.503, -.80 + i * .0212), "brass", .001)
    k.lathe([(.022, -.12), (.034, -.10), (.034, -.07), (.012, -.06), (.012, .06), (.034, .07), (.034, .10), (.022, .12)], "ivory", 12, origin=(0, 1.485, -.62), axis=(1, 0, 0), sharp=25)
    k.lathe([(.0005, -.80), (.07, -.79), (.09, -.74), (.09, -.60), (.07, -.55), (.0005, -.54)], "plate", 16, origin=(0, 1.42, 0), axis=z)
    k.sweep([(-.012, -.02), (.012, -.02), (.012, .02), (-.012, .02)], [(0, 1.44, -.66), (0, 1.60, -.70)], "plate")
    k.end()


def _dial(k, origin, radius, tilt=0.0, needle=None, name=None):
    """An ivory face in a brass bezel, facing +Z, tilted back; its needle turns about its own Z."""
    axis = np.array([0, np.sin(np.radians(tilt)), np.cos(np.radians(tilt))])
    o = np.asarray(origin, float)
    k.lathe([(radius * 1.12, 0), (radius * 1.12, radius * .18), (radius * 1.02, radius * .24), (radius * .98, radius * .10)], "brass", 24, origin=o, axis=axis, sharp=25)
    k.lathe([(radius * .98, radius * .10), (.0005, radius * .10)], "ivory", 24, origin=o, axis=axis)
    up = quat.normalize(np.array([0, 1.0, 0]) - axis * axis[1])
    side = np.cross(up, axis)
    front = o + axis * radius * .115
    for i in range(13):
        a = np.radians(-130 + i * 260 / 12)
        d = side * np.sin(a) + up * np.cos(a)
        w = np.cross(axis, d) * radius * (.022 if i % 3 else .040)
        p, q = front + d * radius * .72, front + d * radius * .90
        k.quad([p + w, p - w, q - w, q + w] if np.dot(np.cross(-2 * w, q - p), axis) > 0 else [p - w, p + w, q + w, q - w], "dark")
    if name:
        keep = k.node
        k.begin(name, front + axis * radius * .03, keep)
        a = np.radians(needle or 0)
        d = side * np.sin(a) + up * np.cos(a)
        w = np.cross(axis, d) * radius * .035
        tip, tail = front + d * radius * .80 + axis * radius * .03, front - d * radius * .2 + axis * radius * .03
        c = [tail - w, tail + w, tip + w * .2, tip - w * .2]
        k.quad(c if np.dot(np.cross(c[1] - c[0], c[2] - c[0]), axis) > 0 else c[::-1], "dark")
        k.lathe([(radius * .08, 0), (radius * .06, radius * .05), (.0005, radius * .06)], "brass", 10, origin=front, axis=axis)
        k.node = keep


def instruments_a(k):
    """A listening-desk: five dials in a sloping face, a row of ivory keys, a horn. Nodes needle_0..4 turn about Z."""
    k.box((-.95, 0, -.38), (.95, .12, .38), "plate", .03)
    k.box((-.88, .12, -.34), (.88, .86, .28), "metal", .025)
    k.prism([(0, 0), (.72, 0), (.72, .78), (.56, .78), (0, .10)], 1.80, "plate", .02, frame=(np.array([-.90, .86, .38]), quat.from_matrix(np.array([[0, 0, 1.0], [0, 1, 0], [-1, 0, 0]]))))
    tilt = 39.5
    for i, (x, r, n) in enumerate(((-.62, .125, -60), (-.31, .125, 20), (0, .165, -15), (.31, .125, 70), (.62, .125, -95))):
        _dial(k, (x, 1.34, .062), r, tilt, n, f"needle_{i}")
    for i in range(16):
        x = -.68 + i * .0905
        k.box((x - .035, .905, .235), (x + .035, .935, .345), "ivory", .006)
    for x in (-.80, .80):
        k.lathe([(.030, .96), (.030, 1.0), (.014, 1.02), (.014, 1.12), (.030, 1.14), (.030, 1.17), (.0005, 1.18)], "brass", 12, origin=(x, 0, .16))
    k.sweep([(np.cos(a) * .035, np.sin(a) * .035) for a in np.linspace(0, 2 * np.pi, 9)[:-1]], [(.55, 1.60, -.27), (.55, 1.86, -.28), (.50, 2.05, -.16), (.42, 2.12, .02)], "brass", smooth=16, scale=np.interp(np.linspace(0, 1, 16), [0, .5, 1], [1, 1.2, 2.4]))
    k.lathe([(.082, 0), (.16, .10), (.27, .16), (.275, .165), (.262, .165), (.15, .115), (.075, .02)], "brass", 24, origin=(.42, 2.12, .02), axis=quat.normalize(np.array([-.3, .22, 1.0])))


def instruments_b(k):
    """A harp of the aether: twenty strings in a ring that has no maker's mark. Node `ring` may turn about Y."""
    k.lathe([(.55, 0), (.55, .08), (.48, .12), (.30, .14), (.16, .24), (.10, .55), (.13, .62), (.13, .68)], "plate", 20, sharp=25)
    k.begin("ring", (0, .68, 0))
    c = np.array([0, 1.52, 0])
    for r, w, m in ((.82, .034, "brass"), (.70, .014, "plate")):
        loop = [c + (np.sin(q) * r, np.cos(q) * r, 0) for q in np.linspace(0, 2 * np.pi, 49)[:-1]]
        k.sweep([(-w * 1.6, -w), (w * 1.6, -w), (w * 1.6, w), (-w * 1.6, w)], loop, m, up=(0, 0, 1), closed=True)
    for i in range(20):
        x = -.60 + i * .0632
        h = np.sqrt(.70**2 - x * x)
        k.box((x - .0022, 1.52 - h, -.0022), (x + .0022, 1.52 + h, .0022), "ivory" if i % 5 else "slit", .0006)
        k.lathe([(.011, 0), (.011, .035), (.0005, .04)], "brass", 6, origin=(x, 1.52 + h * .985, 0))
    k.lathe([(.06, 0), (.085, .03), (.085, .06), (.05, .09), (.0005, .10)], "brass", 16, origin=(0, 2.34, 0)).box((-.10, .66, -.07), (.10, .76, .07), "brass", .02)
    k.end()


def instruments_c(k):
    """A recorder: a paper drum (node `drum`, turns about X) written on by six pens (node `pens`)."""
    k.box((-.80, 0, -.40), (.80, .10, .40), "plate", .025)
    for x in (-.70, .70):
        k.prism([(-.34, .10), (.34, .10), (.24, .62), (.12, 1.12), (-.12, 1.12), (-.24, .62)], .07, "plate", .015, frame=(np.array([x - .035, 0, 0]), quat.from_matrix(np.array([[0, 0, 1.0], [0, 1, 0], [-1, 0, 0]]))))
    k.box((-.66, .10, -.24), (.66, .46, .24), "metal", .02)
    slit_row(k, (-.42, .29, .24), (.28, 0, 0), 4, (0, 1, 0), (0, 0, 1), .16, .05, .03)
    k.begin("drum", (0, 1.0, 0))
    k.lathe([(.0005, -.60), (.05, -.60), (.05, -.58), (.27, -.575), (.27, -.545), (.262, -.54), (.262, .54), (.27, .545), (.27, .575), (.05, .58), (.05, .60), (.0005, .60)], "brass", 32, origin=(0, 1.0, 0), axis=(1, 0, 0), sharp=25)
    k.lathe([(.2645, -.53), (.2645, .53)], "ivory", 40, origin=(0, 1.0, 0), axis=(1, 0, 0))
    k.end()
    k.box((-.72, 1.34, -.10), (.72, 1.38, -.06), "brass", .008)
    for x in (-.70, .70):
        k.box((x - .02, 1.08, -.10), (x + .02, 1.38, -.06), "brass", .006)
    k.begin("pens", (0, 1.36, -.08))
    for i in range(6):
        x = -.45 + i * .18
        k.sweep([(-.004, -.004), (.004, -.004), (.004, .004), (-.004, .004)], [(x, 1.38, -.08), (x + .01, 1.40, .10), (x + .02, 1.22, .16)], "plate")
        k.lathe([(.012, 0), (.016, .02), (.004, .045), (.0005, .05)], "brass", 8, origin=(x + .02, 1.225, .16), axis=(0, -.55, -.83))
    k.end()
    gear(k, (.78, 1.0, 0), (1, 0, 0), .20, .025, 30)
    gear(k, (.78, .74, .06), (1, 0, 0), .09, .025, 13)


def instruments_d(k):
    """Under a bell of glass a metal tongue answers what nobody hears. Node `tongue` rocks about Z."""
    k.lathe([(.46, 0), (.46, .06), (.40, .10), (.34, .10), (.30, .74), (.34, .80), (.42, .82), (.42, .88), (.38, .90), (.0005, .90)], "plate", 8, facet=True, sharp=12)
    for i in range(8):
        a = np.radians(i * 45 + 22.5)
        k.at((np.sin(a) * .325, .42, np.cos(a) * .325), quat.mul(quat.euler(y=i * 45 + 22.5), quat.euler(x=-3.5)))
        k.quad([(-.018, -.20, .004), (.018, -.20, .004), (.018, .20, .004), (-.018, .20, .004)], "slit")
    k.at()
    k.lathe([(.36, .90), (.36, .94), (.335, .95)], "brass", 32, sharp=25)
    k.lathe([(.325, .95), (.325, 1.45), (.300, 1.62), (.22, 1.76), (.10, 1.83), (.0005, 1.845)], "glass", 32)
    k.lathe([(.014, 1.84), (.022, 1.87), (.034, 1.90), (.022, 1.93), (.0005, 1.94)], "brass", 12)
    k.lathe([(.10, .90), (.08, .93), (.012, .95), (.012, 1.60), (.02, 1.61), (.0005, 1.63)], "brass", 12)
    for i, r in enumerate((.20, .165, .13)):
        loop = [(np.sin(q) * r, 1.18 + i * .13, np.cos(q) * r) for q in np.linspace(0, 2 * np.pi, 33)[:-1]]
        k.sweep([(-.006, -.006), (.006, -.006), (.006, .006), (-.006, .006)], loop, "brass", closed=True)
        k.box((-r, 1.177 + i * .13, -.004), (r, 1.183 + i * .13, .004), "brass", .001)
    k.begin("tongue", (0, 1.55, 0))
    k.prism([(-.010, 0), (.010, 0), (.030, -.40), (0, -.52), (-.030, -.40)], .006, "slit", .001, frame=(np.array([0, 1.55, .020]), FLAT))
    k.end()


def conduit(k):
    """A pillar of the Earth-Current, 3.4 m: the coil (node `core`, material kit_current) can die and wake."""
    k.lathe([(.85, 0), (.85, .18), (.70, .26), (.62, .30), (.62, .46), (.50, .55)], "plate", 12, facet=True, sharp=12)
    k.lathe([(.50, 2.85), (.62, 2.94), (.62, 3.10), (.74, 3.18), (.74, 3.40), (.0005, 3.40)], "plate", 12, facet=True, sharp=12)
    for i in range(6):
        a = i * 60
        q = np.radians(a)
        k.sweep([(-.055, -.05), (.055, -.05), (.03, .05), (-.03, .05)], [(np.sin(q) * .58, .40, np.cos(q) * .58), (np.sin(q) * .50, .95, np.cos(q) * .50), (np.sin(q) * .50, 2.45, np.cos(q) * .50), (np.sin(q) * .58, 3.0, np.cos(q) * .58)],
                "plate", up=(np.sin(q), 0, np.cos(q)))
    for y in (.95, 1.70, 2.45):
        k.lathe([(.455, y - .05), (.50, y - .04), (.50, y + .04), (.455, y + .05), (.43, y + .03), (.43, y - .03), (.455, y - .05)], "brass", 24, sharp=25)
    k.begin("core", (0, 1.7, 0))
    for i in range(9):
        y = .62 + i * .245
        k.lathe([(.16, y), (.24, y + .03), (.27, y + .09), (.24, y + .15), (.16, y + .18), (.13, y + .21)], "current" if i % 2 == 0 else "glass", 20)
    k.end()
    k.lathe([(.12, .50), (.12, 2.90)], "dark", 10)


def moving_road(k, length=8.0, width=6.0):
    """Eight metres of the Last Road; repeats along Z. The belt is the node `belt`: scroll or move it, the banks stand still."""
    k.begin("belt", (0, 0, 0))
    for i in range(16):
        z = i * .5
        k.box((-width / 2, -.12, z + .006), (width / 2, 0, z + .494), "floor", .012)
        k.box((-width / 2 + .4, -.004, z + .235), (width / 2 - .4, .008, z + .265), "brass", .004)
    k.end()
    for s in (-1, 1):
        x = s * width / 2
        k.box((x + s * .04, -.35, 0), (x + s * .62, .16, length), "plate", .03)
        k.box((x + s * .12, .155, 0), (x + s * .20, .175, length), "slit", .004)
        k.box((x + s * .62, -.35, 0), (x + s * 1.5, .06, length), "stone", .04)
        for i in range(4):
            k.lathe([(.075, 0), (.075, .5), (.05, .54), (.0005, .55)], "brass", 12, origin=(x + s * .08, -.05, 1 + i * 2), axis=(s, 0, 0))


def diskos_stand(k):
    """Where a Diskos waits for its owner: the staff stands in a cup and leans on nothing; two arms keep it. Origin on the floor under the staff."""
    k.lathe([(.46, 0), (.46, .08), (.42, .11), (.35, .11)], "plate", 8, facet=True)
    k.lathe([(.35, .11), (.35, .125)], "slit", 8, facet=True)
    k.lathe([(.37, .125), (.37, .17), (.33, .20), (.0005, .20)], "plate", 8, facet=True)
    k.lathe([(.078, .20), (.078, .32), (.066, .34), (.048, .34), (.046, .23), (.0005, .23)], "brass", 14)
    k.box((-.035, .20, -.23), (.035, 1.20, -.16), "metal", .012).box((-.055, 1.18, -.25), (.055, 1.24, -.14), "brass", .012)
    k.box((-.075, .20, -.27), (.075, .30, -.12), "plate", .015)
    for y in (.60, 1.08):
        k.box((-.05, y - .035, -.24), (.05, y + .035, -.15), "brass", .010)
        for s in (-1, 1):
            k.sweep([(-.010, -.018), (.010, -.018), (.010, .018), (-.010, .018)], [(s * .020, y, -.16), (s * .056, y, -.09), (s * .058, y, -.01), (s * .044, y, .045)], "brass", smooth=4)
    return k


def weapon_ancient(k):
    """One of the three that sleep in the sides of the Pyramid, 22 m long. `yoke` turns about Y, `barrel` about X; rings charge_0..5 light in turn."""
    k.lathe([(7.0, 0), (7.0, .8), (6.4, 1.2), (5.2, 1.2), (4.6, 2.2), (3.4, 2.8)], "metal", 24, facet=True, sharp=12)
    slit_row(k, (0, .4, 7.05), (0, 0, 0), 1, (0, 1, 0), (0, 0, 1), 1.6, .16, .08)
    k.begin("yoke", (0, 2.8, 0))
    k.lathe([(3.5, 2.8), (3.8, 3.0), (3.8, 3.6), (3.2, 3.9), (.0005, 3.9)], "plate", 24, facet=True, sharp=12)
    gear(k, (0, 3.3, 0), (0, 1, 0), 4.2, .35, 60)
    for s in (-1, 1):
        k.prism([(-3.0, 0), (3.0, 0), (1.9, 3.8), (1.2, 6.0), (-1.2, 6.0), (-1.9, 3.8)], .9, "metal", .1, frame=(np.array([s * 2.7 - .45, 3.7, 0]), quat.from_matrix(np.array([[0, 0, 1.0], [0, 1, 0], [-1, 0, 0]]))))
        k.lathe([(1.5, 0), (1.5, .4), (1.1, .7), (.0005, .8)], "brass", 24, origin=(s * 3.15, 8.4, 0), axis=(s, 0, 0), sharp=25)
    k.begin("barrel", (0, 8.4, 0), "yoke")
    o, z = (0, 8.4, 0), (0, 0, 1)
    k.lathe([(.0005, -6.4), (1.3, -6.3), (2.0, -5.6), (2.0, -2.4), (2.3, -2.2), (2.3, 2.0), (1.9, 2.4), (1.25, 5.0), (1.05, 13.6), (1.35, 14.0), (1.55, 15.2), (1.2, 15.4), (.85, 15.4), (.85, 13.0), (.0005, 12.6)], "metal", 24, origin=o, axis=z, sharp=18)
    for i in range(8):
        a = np.radians(i * 45)
        d = np.array([np.sin(a), np.cos(a), 0])
        k.sweep(rib(.42, .55), [np.array(o) + d * 1.95 + (0, 0, -5.5), np.array(o) + d * 2.25 + (0, 0, 1.9), np.array(o) + d * 1.2 + (0, 0, 5.2), np.array(o) + d * 1.0 + (0, 0, 13.4)], "plate", up=d)
    for i in range(6):
        k.begin(f"charge_{i}", (0, 8.4, 0), "barrel")
        zz, r = 5.8 + i * 1.35, 1.72 - i * .05
        k.lathe([(r - .22, zz), (r, zz + .08), (r, zz + .34), (r - .22, zz + .42)], "current", 24, origin=o, axis=z)
        k.lathe([(r - .25, zz - .16), (r + .10, zz - .10), (r + .10, zz + .02), (r - .25, zz + .02)], "brass", 24, origin=o, axis=z, sharp=25)
    k.end()


def meadow_gate(k):
    """The gate that sticks: oak, five bars, one brace, an iron latch. Node `gate` turns about Y on the left post; it is 2.3 m wide."""
    rng = np.random.default_rng(4)
    for x, h, r in ((-1.25, 1.42, 3), (1.25, 1.36, -2)):
        k.at((x, 0, 0), quat.euler(z=r * .6, x=rng.normal(0, 1)))
        k.box((-.085, -.3, -.085), (.085, h, .085), "wood", .018).prism([(-.095, 0), (.095, 0), (0, .07)], .19, "wood", .01, frame=(np.array([0, h, -.095]), FLAT))
    k.at()
    k.begin("gate", (-1.14, 0, 0))
    k.box((-1.13, .16, -.035), (-1.03, 1.30, .035), "wood", .012).box((1.02, .20, -.030), (1.11, 1.22, .030), "wood", .012)
    for i, y in enumerate((.26, .47, .69, .92, 1.17)):
        k.at((0, y, 0), quat.euler(z=rng.normal(0, .5)))
        k.box((-1.05, -.045, -.020 + .003 * (i % 2)), (1.05, .045, .020), "wood", .009)
    k.at().sweep([(-.040, -.014), (.040, -.014), (.040, .014), (-.040, .014)], [(-1.02, .28, .034), (.98, 1.16, .034)], "wood", up=(0, 0, 1))
    for y in (.32, 1.10):
        k.box((-1.19, y - .02, .036), (-.72, y + .02, .046), "plate", .003).lathe([(.018, y - .05), (.018, y + .05)], "plate", 10, origin=(-1.16, 0, .02))
        k.bolts([(-.98, y, .046), (-.86, y, .046), (-.76, y, .046)], (0, 0, 1), .010, "plate")
    k.box((.92, .985, .036), (1.16, 1.010, .048), "plate", .003).lathe([(.009, 0), (.009, .05), (.018, .055), (.018, .075), (.0005, .08)], "plate", 8, origin=(.98, .997, .046), axis=(0, 0, 1))
    k.end()
    k.box((1.13, .96, .03), (1.17, 1.06, .075), "plate", .004)


def bier(k):
    """The low bier of the Last Road, 2.2 m long, its white cloth sewn with yellow flowers (the cloth is the prop bier_garment)."""
    for s in (-1, 1):
        for z in (-.85, .85):
            k.lathe([(.055, 0), (.065, .03), (.040, .06), (.032, .22), (.050, .27), (.050, .30)], "brass", 12, origin=(s * .34, 0, z), sharp=25)
        k.box((s * .36 - .022, .30, -1.12), (s * .36 + .022, .37, 1.12), "plate", .010)
        k.lathe([(.022, 0), (.026, .02), (.026, .20), (.018, .23), (.0005, .24)], "brass", 10, origin=(s * .36, .335, 1.10), axis=(0, 0, 1)).lathe([(.022, 0), (.026, .02), (.026, .20), (.018, .23), (.0005, .24)], "brass", 10, origin=(s * .36, .335, -1.10), axis=(0, 0, -1))
    k.box((-.37, .32, -1.06), (.37, .38, 1.06), "wood", .012)
    k.box((-.345, .375, -1.02), (.345, .455, 1.02), "cloth", .036)
    k.box((-.22, .45, -1.00), (.22, .53, -.70), "cloth", .040)
