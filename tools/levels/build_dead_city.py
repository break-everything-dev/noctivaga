#!/usr/bin/env python3
"""Generate the inside of the Lesser Redoubt: the part of its lowest tier that chapter 5 walks through.

Usage: build_dead_city.py REPO_ROOT WORK_DIR      (Blender's Python)

Then: godot --headless --path REPO --script res://tools/world/godot/meshes_to_res.gd -- WORK_DIR res://assets/models/dead_city

Plan, in metres. The outer wall runs along z = 0; outside is south (+z). The Wanderer enters by the
gate at x = 0 and leaves by the west door at x = -139.

  gate hall     x -16..16    z -44..-2   floor 0
  stair         x -38..-16   z -34..-24  0 to 9
  landing       x -44..-38   z -34..-2   9
  corridor      x -84..-44   z -21..-16  9, with a home to the north, a school and the
                                         speaking room to the south
  great hall    x -132..-84  z -52..-2   floor 0, gallery at 9, something asleep
  current room  x -146..-132 z -24..-2   floor 0
"""
import pathlib
import sys

import numpy as np

from masonry import Building, turn, write_scene

WALL_TOP = 36.0


def outer_wall(b: Building) -> None:
    """The lowest tier seen from outside, with the gate, the west door, and windows for whoever lives there."""
    windows_low = [x for x in range(-126, 60, 7)]
    high = []
    openings = [(150 - 143, 150 - 135, 0.0, 6.0), (150 - 6, 150 + 6, 0.0, 13.0)]
    # The wall is built in bands so that windows can sit at several heights.
    b.wall("outer", (-150, -1), (60, -1), 0, 13, 2.0, openings + _slits(windows_low, 150, 9.9, 12.4, skip=[(-146, -132), (-10, 10)]), 7.0, courses=(13.0,))
    b.wall("outer", (-150, -1), (60, -1), 13, 24, 2.0, _slits(windows_low, 150, 2.5, 8.0, skip=[(-9, 9)]), 7.0, courses=(24.0,))
    b.wall("outer", (-150, -1.4), (60, -1.4), 24, WALL_TOP, 2.8, _slits(windows_low, 150, 3.0, 7.5), 7.0, courses=(WALL_TOP,))
    # It goes on to both sides, lower and more broken, until the night has it.
    for x0, x1, top in ((-232, -152, 31), (-330, -232, 25), (-450, -330, 17), (62, 150, 30), (150, 250, 24), (250, 380, 16)):
        b.wall("outer", (x0, -1.4), (x1, -1.4), -8, top, 2.8, _slits(range(x0 + 12, x1 - 8, 14), -x0, 19 if top > 28 else 15, 25 if top > 28 else 20), 14.0, courses=(top,))
    broken = (-42, -56, -70, -112, -126)  # panes that are gone, where somebody will want to look out
    for x in windows_low:
        for y0, y1 in ((9.9, 12.4), (15.5, 21.0), (27.0, 31.5)):
            if y0 < 14 and (-146 < x < -132 or -10 < x < 10):
                continue
            if y0 == 15.5 and -9 < x < 9 or y0 < 24 and x in broken:
                continue
            b.block("glass", (x + 0.6, (y0 + y1) / 2, -1.35), (1.3, y1 - y0 + 0.1, 0.05), solid=False, bevel=0.0, tone=b.random.uniform(0, 1))
    # The gatehouse stands out from the wall.
    for side in (-1, 1):
        b.span("outer", (side * 7.2, 0, -0.5), (side * 13.5, 21, 6.5), bevel=0.25, tone=0.45)
        b.span("outer", (side * 7.8, 21, 0), (side * 12.9, 25, 5.5), bevel=0.3, tone=0.55)
        for y in (6.0, 14.0, 20.4):
            b.span("outer", (side * 6.95, y, -0.4), (side * 13.8, y + 0.5, 6.85), solid=False, bevel=0.1)
    b.arch("outer", (-7.4, 2.8), (7.4, 2.8), 9.0, 6.5, deep=5.0, thick=1.5, parts=13)
    b.span("outer", (-7.4, 16.6, -0.5), (7.4, 21, 5.0), bevel=0.2)
    # Two leaves of grey metal, thrown open outwards: from the inside.
    for side in (-1, 1):
        rot = turn(side * 112)
        hinge = np.array([side * 6.0, 6.2, 3.2])
        leaf = rot @ np.array([-side * 2.9, 0, 0])
        b.block("metal", hinge + leaf, (5.8, 12.4, 0.5), rot, bevel=0.06, surface="metal", tone=0.5)
        for y in (-4.6, -1.6, 1.6, 4.6):
            b.block("metal", hinge + leaf + np.array([0, y, 0]), (5.9, 0.35, 0.72), rot, solid=False, bevel=0.08)


def _slits(xs, origin, sill, head, skip=()):
    return [(x + origin, x + origin + 1.2, sill, head) for x in xs if not any(a < x < c for a, c in skip)]


def gate_hall(b: Building) -> None:
    b.span("floor", (-16.6, -0.6, -44.6), (16.6, 0.12, 6.5), bevel=0.0, tone=0.5)
    b.wall("stone", (-16.5, -2), (-16.5, -44), 0, 24, 1.0, [(23, 30, 0, 6.2)], 5.4, courses=(8.0, 16.0))
    b.wall("stone", (16.5, -2), (16.5, -44), 0, 24, 1.0, [], 5.4, courses=(8.0, 16.0))
    b.wall("stone", (-16, -44.5), (16, -44.5), 0, 24, 1.0, [(6, 10, 0, 7), (14, 18, 0, 7), (22, 26, 0, 7)], 4.0, courses=(8.0, 16.0))
    for x in (-8.0, 0.0, 8.0):  # lifts that will not come
        b.span("metal", (x - 2.0, 0, -45.6), (x + 2.0, 7.0, -45.2), bevel=0.04, surface="metal")
        b.span("metal", (x - 0.12, 0, -45.2), (x + 0.12, 7.0, -45.05), solid=False)
        for y in (1.2, 3.6, 6.0):
            b.span("metal", (x - 1.9, y, -45.2), (x + 1.9, y + 0.12, -45.1), solid=False)
    for i, z in enumerate((-9.0, -17.0, -25.0, -33.0)):
        for x in (-9.0, 9.0):
            fallen = (i, x) == (2, 9.0)
            b.column("stone", x, z, 0.1, 15.0, 1.05, broken=3.4 if fallen else None)
        b.arch("stone", (-9, z), (9, z), 15.0, 7.5, parts=15, missing=(9, 10, 11, 12) if i == 2 else ())
        for x in (-9.0, 9.0):
            b.arch("stone", (x, z), (np.sign(x) * 16, z), 15.0, 4.0, parts=7, thick=0.6)
        if i < 3:
            for x in (-9.0, 9.0):
                b.arch("stone", (x, z), (x, z - 8), 15.0, 3.6, parts=9, thick=0.6)
    b.span("stone", (-17, 23.4, -45), (17, 24.6, -1), solid=False, tone=0.3)
    # The fallen column and what it brought down.
    b.lump("stone", (11.6, 1.05, -21.4), (2.0, 2.0, 5.2), yaw=52, bevel=0.4)
    b.lump("stone", (7.4, 0.9, -18.6), (1.8, 1.9, 2.8), yaw=20, pitch=8, bevel=0.4)
    for _ in range(26):
        x, z = b.random.uniform(4, 15), b.random.uniform(-31, -15)
        s = b.random.uniform(0.2, 0.9)
        b.lump("stone", (x, s * 0.3, z), (s * 1.4, s * 0.8, s), *b.random.uniform(0, 90, 3), solid=s > 0.6, bevel=0.08)


def stair(b: Building) -> None:
    b.stair("floor", (-18.5, -29), (-36.5, -29), 0.12, 9.12, 9.4)
    b.span("floor", (-18.6, -0.6, -34), (-16, 0.12, -24), bevel=0.0)
    b.wall("stone", (-16, -23.5), (-38, -23.5), 0, 22, 1.0, [], 4.4)
    b.wall("stone", (-16, -34.5), (-38, -34.5), 0, 22, 1.0, [], 4.4)
    for i in range(5):
        x = -18.5 - i * 4.4
        y = 9.0 + i * 2.2
        b.arch("stone", (x, -34), (x, -24), y, 4.0, parts=11, thick=0.7)
    b.block("stone", (-27, 19.6, -29), (25, 1.0, 12), turn(0, 0, -26.5), solid=False, tone=0.3)
    # Marks cut into the left wall at the height of a hand, for people without a light.
    for i in range(38):
        x = -18.0 - i * 0.49
        y = 0.12 + max(-18.5 - x, 0) * 0.5 + 1.12
        for j in range(3):
            b.block("notch", (x + j * 0.06 - 0.06, y + (j - 1) * 0.055, -23.965), (0.032, 0.2, 0.06), turn(0, 0, 14), solid=False, bevel=0.0, tone=0.5)
        if i % 9 == 4:
            b.block("notch", (x + 0.24, y, -23.965), (0.2, 0.035, 0.06), solid=False, bevel=0.0, tone=0.5)


def landing_and_corridor(b: Building) -> None:
    top, y = 17.0, 9.0
    b.span("floor", (-44.5, y - 0.7, -34.5), (-36.4, y + 0.12, -2), bevel=0.0)
    b.span("floor", (-84, y - 0.7, -34), (-44.4, y + 0.12, -2), bevel=0.0)
    b.wall("stone", (-38, -24), (-38, -2), y, top, 1.0, [], 5.0)
    b.wall("stone", (-38, -34.5), (-44, -34.5), y, top, 1.0, [], 5.0)
    b.wall("stone", (-44.5, -2), (-44.5, -34), y, top, 1.0, [(14.2, 18.8, 0, 5.0)], 5.0, courses=(y + 5.6,))
    # Corridor, z -21..-16.
    b.wall("stone", (-45, -15.5), (-84, -15.5), y, top, 1.0, [(5.5, 7.3, 0, 3.2), (25, 26.8, 0, 3.2)], 5.0, courses=(y + 5.6,))
    b.wall("stone", (-45, -21.5), (-84, -21.5), y, top, 1.0, [(6.5, 8.3, 0, 3.2), (17, 18.6, 0, 3.2)], 5.0, courses=(y + 5.6,))
    for x in range(-49, -83, -5):
        b.arch("stone", (x, -21), (x, -16), y + 5.6, 2.0, parts=7, deep=0.6, thick=0.45)
    b.span("stone", (-84, top - 0.4, -34), (-38, top + 0.6, -2), solid=False, tone=0.3)
    # The roof of the corridor has come down, so the way on leads through the school.
    for i in range(16):
        x, z, s = b.random.uniform(-66.0, -60.0), b.random.uniform(-20.6, -16.4), b.random.uniform(1.2, 2.6)
        b.lump("stone", (x, y + s * 0.35 + (i % 4) * 0.9, z), (s * 1.4, s * 0.9, s), *b.random.uniform(0, 90, 3), solid=False, bevel=0.18)
    b.collide((-63, y + 3, -18.5), (6.4, 7, 5.6))
    for _ in range(34):
        x, z, s = b.random.uniform(-69, -62), b.random.uniform(-33, -23), b.random.uniform(0.4, 1.7)
        b.lump("stone", (x, y + s * 0.3, z), (s * 1.5, s * 0.8, s), *b.random.uniform(0, 90, 3), solid=s > 0.6, bevel=0.1)


def home(b: Building) -> None:
    """A table laid for five. North of the corridor, x -58..-46, z -33..-22."""
    y = 9.12
    b.wall("stone", (-46, -34), (-58, -34), 9, 17, 1.0, [], 4.0)
    b.wall("stone", (-58.5, -22), (-58.5, -34), 9, 17, 1.0, [], 4.0)
    b.span("wood", (-53.6, y + 0.72, -29.0), (-50.6, y + 0.8, -27.6), bevel=0.015, tone=0.6)
    for x in (-53.4, -50.8):
        for z in (-28.8, -27.8):
            b.span("wood", (x - 0.05, y, z - 0.05), (x + 0.05, y + 0.72, z + 0.05), solid=False, bevel=0.01)
    seats = [(-53.0, -27.0, 0), (-52.0, -27.05, 4), (-51.1, -26.9, -9), (-52.6, -29.7, 180), (-51.4, -29.6, 176)]
    for x, z, yaw in seats:
        rot = turn(yaw)
        b.block("wood", (x, y + 0.42, z), (0.42, 0.05, 0.4), rot, bevel=0.012)
        for dx, dz in ((-0.17, -0.16), (0.17, -0.16), (-0.17, 0.16), (0.17, 0.16)):
            b.block("wood", np.array([x, y + 0.2, z]) + rot @ np.array([dx, 0, dz]), (0.045, 0.4, 0.045), rot, solid=False, bevel=0.008)
        at_table = np.array([x, y + 0.8, -28.02 if z > -28 else -28.6])
        b.column("clay", at_table[0], at_table[2], at_table[1], at_table[1] + 0.06, 0.075, sides=12, broken=at_table[1] + 0.055)
        b.block("metal", at_table + [0.17, 0.006, 0.0], (0.02, 0.012, 0.17), solid=False, bevel=0.003)
    b.colliders = [c for c in b.colliders if not (c["kind"] == "cylinder" and c["radius"] < 0.2)]
    b.column("clay", -52.1, -28.3, y + 0.8, y + 1.0, 0.1, sides=14, broken=y + 1.02)
    b.colliders.pop()
    for i, (x, long) in enumerate(((-57.4, 2.0), (-57.4, 1.9), (-47.2, 2.0))):  # beds
        z = -24.4 - i * 3.0 if i < 2 else -31.5
        b.span("wood", (x - 0.55, y + 0.1, z - long / 2), (x + 0.55, y + 0.34, z + long / 2), bevel=0.03)
        b.span("cloth", (x - 0.5, y + 0.34, z - long / 2 + 0.06), (x + 0.5, y + 0.5, z + long / 2 - 0.06), bevel=0.08, solid=False)
        b.lump("cloth", (x, y + 0.55, z + 0.1), (0.96, 0.12, long * 0.62), yaw=5 - i * 6, roll=3, bevel=0.05, solid=False)


def school(b: Building) -> None:
    """South of the corridor, x -58..-46, z -15..-2. The sun hangs on the west wall."""
    y = 9.12
    b.wall("stone", (-58.5, -15), (-58.5, -2), 9, 17, 1.0, [(9.4, 11.2, 0, 3.0)], 4.4)
    # A narrow place for coats between the school and the next room, with pegs at a child's height.
    for i in range(9):
        z = -14.4 + i * 0.52
        b.block("wood", (-60.4, y + 1.12, z), (0.16, 0.05, 0.05), solid=False, bevel=0.01)
        if i in (0, 2, 3, 6):
            b.lump("cloth", (-60.38, y + 0.72, z), (0.14, 0.78, 0.36), pitch=b.random.uniform(-4, 4), solid=False, bevel=0.05)
    for row in range(3):
        for seat in range(2):
            x, z = -54.4 + row * 2.7, -11.0 + seat * 4.6
            b.span("wood", (x - 0.24, y + 0.5, z - 0.9), (x + 0.24, y + 0.55, z + 0.9), bevel=0.012)
            b.span("wood", (x + 0.55, y + 0.28, z - 0.8), (x + 0.83, y + 0.32, z + 0.8), bevel=0.012)
            for dz in (-0.8, 0.8):
                b.span("wood", (x - 0.2, y, z + dz - 0.03), (x + 0.2, y + 0.5, z + dz + 0.03), solid=False, bevel=0.008)
                b.span("wood", (x + 0.58, y, z + dz * 0.85 - 0.03), (x + 0.8, y + 0.28, z + dz * 0.85 + 0.03), solid=False, bevel=0.008)
    b.span("wood", (-57.9, y + 1.0, -10.6), (-57.96, y + 3.0, -6.4), solid=False, bevel=0.02)


def speaking_room(b: Building) -> None:
    """Where she said good night: x -77..-61, z -15..-2."""
    y = 9.12
    b.wall("stone", (-61.0, -15), (-61.0, -2), 9, 17, 1.0, [(9.4, 11.2, 0, 3.0)], 4.4)
    b.wall("stone", (-77.0, -15), (-77.0, -2), 9, 17, 1.0, [], 4.4)
    # The instrument: a cabinet of grey metal under the window, with a horn.
    b.span("metal", (-70.6, y, -3.7), (-66.4, y + 0.95, -2.6), bevel=0.03, surface="metal")
    b.span("metal", (-70.4, y + 0.95, -3.3), (-66.6, y + 2.3, -2.6), bevel=0.05, surface="metal")
    for i in range(7):
        x = -70.0 + i * 0.5
        b.block("notch", (x + 0.15, y + 1.95, -3.31), (0.26, 0.26, 0.03), solid=False, bevel=0.01)
        b.block("metal", (x + 0.15, y + 1.5, -3.36), (0.06, 0.2, 0.12), turn(0, 25 - i * 9), solid=False, bevel=0.01)
    b.span("wood", (-69.3, y + 0.42, -5.0), (-68.3, y + 0.47, -4.5), bevel=0.015)
    for x in (-69.2, -68.4):
        b.span("wood", (x - 0.03, y, -4.95), (x + 0.03, y + 0.42, -4.55), solid=False, bevel=0.008)
    b.lump("cloth", (-68.8, y + 0.5, -4.75), (0.7, 0.07, 0.42), yaw=8, solid=False, bevel=0.03)
    for i in range(4):  # shelves with rolls and books
        b.span("wood", (-76.4, y + 0.5 + i * 0.55, -13.6), (-76.0, y + 0.54 + i * 0.55, -8.4), solid=i == 1, bevel=0.01)
        for j in range(22):
            if b.random.random() < 0.72:
                h, z = b.random.uniform(0.24, 0.42), -13.4 + j * 0.22
                b.lump("cloth" if j % 3 else "wood", (-76.2, y + 0.54 + i * 0.55 + h / 2, z), (0.28, h, 0.07), roll=0, pitch=b.random.uniform(-6, 6), solid=False, bevel=0.01)


def great_hall(b: Building) -> None:
    top = 30.0
    gallery = 9.0
    # Floor: stone in the south, sunk under dark water in the north.
    b.span("floor", (-132, -0.6, -37), (-84, 0.12, -2), bevel=0.0)
    b.span("floor", (-132, -0.9, -52), (-84, -0.2, -37), bevel=0.0, surface="water")
    b.wall("stone", (-84.5, -2), (-84.5, -52), 0, top, 1.0, [(14.6, 18.4, 9.0, 14.5)], 6.0, courses=(9.0, 19.0))
    b.wall("stone", (-132.5, -2), (-132.5, -52), 0, top, 1.0, [(8.0, 11.5, 0, 5.0)], 6.0, courses=(9.0, 19.0))
    b.wall("stone", (-84, -52.5), (-132, -52.5), 0, top, 1.0, [], 6.0, courses=(9.0, 19.0))
    for z in (-14.0, -40.0):
        for x in (-94.0, -108.0, -122.0):
            broken = (x, z) == (-108.0, -40.0)
            b.column("stone", x, z, -0.9 if z < -37 else 0.1, 19.0, 1.35, sides=18, broken=8.0 if broken else None)
    for x in (-94.0, -108.0, -122.0):
        gone = tuple(range(5, 17)) if x == -108.0 else ()
        b.arch("stone", (x, -40), (x, -14), 19.0, 9.0, parts=19, deep=1.3, thick=1.1, missing=gone)
        b.arch("stone", (x, -14), (x, -2), 19.0, 5.0, parts=9, deep=1.0, thick=0.8)
        b.arch("stone", (x, -40), (x, -52), 19.0, 5.0, parts=9, deep=1.0, thick=0.8)
    b.span("stone", (-132, top - 0.5, -52), (-84, top + 0.7, -2), solid=False, tone=0.25)
    # Gallery: east side whole, north side broken in the middle.
    b.span("floor", (-90, gallery - 0.7, -52), (-84, gallery + 0.12, -10), bevel=0.05)
    b.span("floor", (-103, gallery - 0.7, -52), (-90, gallery + 0.12, -47), bevel=0.05)
    b.span("floor", (-126, gallery - 0.7, -52), (-110.5, gallery + 0.12, -47), bevel=0.05)
    b.block("metal", (-106.8, gallery + 0.06, -49.3), (9.4, 0.34, 1.15), turn(4, 0, 1.2), surface="metal", bevel=0.03)
    for rail in ((-90, -47, -90, -10.6), (-103, -47, -90.4, -47), (-126, -47, -110.5, -47)):
        x0, z0, x1, z1 = rail
        long = np.hypot(x1 - x0, z1 - z0)
        for i in range(int(long // 2) + 1):
            t = min(i * 2.0 / long, 1.0)
            p = (x0 + (x1 - x0) * t, z0 + (z1 - z0) * t)
            b.block("metal", (p[0], gallery + 0.62, p[1]), (0.09, 1.0, 0.09), solid=False, bevel=0.015)
        for h in (0.55, 1.1):
            b.span("metal", (min(x0, x1) - 0.04, gallery + h, min(z0, z1) - 0.04), (max(x0, x1) + 0.04, gallery + h + 0.07, max(z0, z1) + 0.04), solid=False, bevel=0.02)
        b.collide(((x0 + x1) / 2, gallery + 0.7, (z0 + z1) / 2), (max(abs(x1 - x0), 0.12), 1.2, max(abs(z1 - z0), 0.12)), surface="metal")
    # Down: a broad stair under the windows, and in the far corner a slab that fell well.
    b.stair("floor", (-108, -6.2), (-90, -6.2), 0.12, 9.12, 5.4)
    b.span("floor", (-90, 8.3, -10), (-84, 9.12, -2), bevel=0.0)
    angle = np.degrees(np.arctan2(9.2, 15.0))
    b.block("stone", (-129, 4.35, -39.8), (5.4, 0.8, 18.4), turn(0, angle, 0), bevel=0.15, tone=0.6)
    b.span("floor", (-132, gallery - 0.7, -52), (-126, gallery + 0.12, -47), bevel=0.05)
    for _ in range(40):
        x, z, s = b.random.uniform(-131, -86), b.random.uniform(-50, -39), b.random.uniform(0.3, 1.4)
        b.lump("stone", (x, -0.3 + s * 0.2, z), (s * 1.5, s * 0.8, s), *b.random.uniform(0, 90, 3), solid=s > 0.55, bevel=0.1)


def current_room(b: Building) -> None:
    b.span("floor", (-146, -0.6, -24), (-132, 0.12, 1.4), bevel=0.0)
    b.wall("stone", (-146.5, -2), (-146.5, -24), 0, 14, 1.0, [], 4.4, courses=(6.4,))
    b.wall("stone", (-133, -24.5), (-146, -24.5), 0, 14, 1.0, [], 4.0, courses=(6.4,))
    b.span("stone", (-147, 13.6, -25), (-132, 14.6, -1), solid=False, tone=0.3)
    # The great conduit: rings of grey metal round a pipe as thick as a man is tall, broken open.
    for x0, x1 in ((-146, -141.4), (-137.2, -133)):
        for a in range(12):
            angle = a * np.pi / 6
            c = np.array([(x0 + x1) / 2, 2.6 + np.cos(angle) * 1.05, -21.8 + np.sin(angle) * 1.05])
            b.block("metal", c, (x1 - x0, 0.2, 0.6), turn(0, np.degrees(angle)), solid=False, bevel=0.02, tone=0.4)
        b.collide(((x0 + x1) / 2, 2.6, -21.8), (x1 - x0, 2.4, 2.4), surface="metal")
        for x in np.arange(x0 + 0.5, x1, 1.6):
            for a in range(12):
                angle = a * np.pi / 6
                c = np.array([x, 2.6 + np.cos(angle) * 1.25, -21.8 + np.sin(angle) * 1.25])
                b.block("metal", c, (0.34, 0.26, 0.72), turn(0, np.degrees(angle)), solid=False, bevel=0.03, tone=0.7)
    for x in (-143.4, -135.4):
        b.span("stone", (x - 0.7, 0, -23.4), (x + 0.7, 1.4, -20.4), bevel=0.1)
    # The west door, shut. The chapter slides it into the wall when the current wakes.
    for i in range(-3, 4):
        z = -21.8
        b.block("light", (-139.3 + i * 0.5, 2.6 + b.random.uniform(-0.25, 0.25), z + b.random.uniform(-0.25, 0.25)), (0.5, 0.05, 0.05), turn(*b.random.uniform(-25, 25, 3)), solid=False, bevel=0.0, tone=0.5)


def main() -> None:
    root, work = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    b = Building()
    for part in (outer_wall, gate_hall, stair, landing_and_corridor, home, school, speaking_room, great_hall, current_room):
        part(b)
    b.occlude()
    print(b.write(work, "dead_city"))
    folder = "res://assets/models/dead_city/"
    meshes = {m.title(): (f"{folder}dead_city_{m}.res", f"{folder}materials/{m}.tres") for m in b.meshes}
    write_scene(root / "assets/models/dead_city/dead_city.tscn", "DeadCity", meshes, b.colliders)
    print(len(b.colliders), "colliders")


if __name__ == "__main__":
    main()
