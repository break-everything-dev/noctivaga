#!/usr/bin/env python3
"""Generate the House of Silence and the Headland From Which Strange Things Peer.

Usage: build_house.py WORK_DIR

The House faces +Z. Exactly one thing about it is homely: the front door, at the size of a man,
with its steps and two clipped bushes. The plain friendly wall behind that door simply does not
stop: storey upon storey, gables out of gables, chimneys on chimneys, each smaller than the one
below, 160 m up. One half is the exact mirror of the other. From afar the whole outline is still
that of a house. Vertex colour: r shade, g material, b cell width, a light (all explained below).
"""
import pathlib
import sys

import numpy as np

from meshkit import Mesh, smooth_normals, unit, write_glb
from region.noise import Noise, smoothstep


# Material ids in vertex green: the shader turns them into limewash, slate, timber, brick, stone.
WALL, ROOF, TIMBER, BRICK, STONE, LEAF = 0.0, 0.2, 0.4, 0.6, 0.8, 1.0
# Vertex alpha. GRID walls are full of windows: the shader draws one in every whole cell of UV,
# with a room behind it. Vertex blue is the width of a cell, in units of 4 m; storeys are
# STOREY times as high as a cell is wide.
GRID, HALL, REVEAL, PLAIN = 1.0, 0.7, 0.3, 0.0
STOREY = 1.1
# From here up the House is a mesh of its own, which dissolves into the air.
SPLIT = 104.0


class House:
    """Collects quads. Everything is written for x >= 0 and mirrored, so it cannot be uneven."""

    def __init__(self) -> None:
        self.lower, self.upper = Mesh(), Mesh()

    def quad(self, corners, outward, kind: float, light: float = PLAIN, shade: float = 1.0, uv=None, cell: float = 0.0) -> None:
        """uv: a function of the final point (already mirrored) and the side, for GRID walls."""
        for sign in (1, -1):
            points = [np.array([sign * c[0], c[1], c[2]], float) for c in corners]
            out = np.array([sign * outward[0], outward[1], outward[2]], float)
            normal = unit(np.cross(points[1] - points[0], points[2] - points[0]))
            order = [(0, 1, 2), (0, 2, 3)][: len(points) - 2]
            if normal @ out < 0:
                normal, order = -normal, [(i, k, j) for i, j, k in order]
            if uv is not None:
                coords = np.array([uv(p, sign) for p in points], float)
            else:
                along = [p[0] if abs(normal[2]) >= abs(normal[0]) else p[2] for p in points]
                rise = [p[1] / max(np.sqrt(1 - normal[1] ** 2), 0.3) if abs(normal[1]) < 0.9 else p[2] for p in points]
                coords = np.stack([along, rise], 1)
            mesh = self.upper if max(p[1] for p in points) > SPLIT else self.lower
            mesh.add(points, np.tile(normal, (len(points), 1)), coords, [shade, kind, cell / 4.0, light], order)

    def box(self, x0, x1, y0, y1, z0, z1, kind: float, shade: float = 1.0) -> None:
        for corners, out in (
            ([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], (0, 0, 1)),
            ([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)], (0, 0, -1)),
            ([(x1, y0, z0), (x1, y0, z1), (x1, y1, z1), (x1, y1, z0)], (1, 0, 0)),
            ([(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)], (-1, 0, 0)),
            ([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], (0, 1, 0)),
        ):
            self.quad(corners, out, kind, PLAIN, shade)

    def front(self, x0, x1, z, y0, y1, cell, skip: float = 0.0) -> None:
        """A wall of windows that looks to +Z. x0 = 0 joins its own mirror image into one wall."""
        left = -x1 if x0 == 0 else x0
        x0 = max(x0, skip)
        uv = lambda p, s: ((p[0] - (left if s > 0 or left < 0 else -x1)) / cell, (p[1] - y0) / (cell * STOREY))  # noqa: E731
        self.quad([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], (0, 0, 1), WALL, GRID, 1.0, uv, cell)

    def side(self, x, z0, z1, y0, y1, cell, sign: int) -> None:
        """The same, looking along x. Cells run the way the shader expects: up x normal."""
        def uv(p, s):
            u = (z1 - p[2]) if sign * s > 0 else (p[2] - z0)
            return u / cell, (p[1] - y0) / (cell * STOREY)

        self.quad([(x, y0, z0), (x, y0, z1), (x, y1, z1), (x, y1, z0)], (sign, 0, 0), WALL, GRID, 0.85, uv, cell)

    def band(self, x0, x1, front, deep, base, storeys, cells, door: bool = False) -> tuple[float, float]:
        """A few storeys of plain wall, `cells` windows wide. Returns its top and its cell width."""
        cell = (x1 - x0) * (2 if x0 == 0 else 1) / cells
        top = base + storeys * cell * STOREY
        back = front - max(round(deep / cell), 1) * cell
        first = base + cell * STOREY if door else base
        self.front(x0, x1, front, first, top, cell)
        if door:
            self.front(x0, x1, front, base, first, cell, cell / 2)
        self.side(x1, back, front, base, top, cell, 1)
        if x0 > 0:
            self.side(x0, back, front, base, top, cell, -1)
        # A string course, the only ornament there is.
        self.box(x0, x1 + 0.14, top - 0.16, top + 0.10, front - 0.2, front + 0.16, STONE, 0.9)
        return top, cell

    def gable(self, x0, x1, front, deep, eaves, cell, pitch: float = 1.8, over: float = 0.45) -> float:
        """A steep roof with its triangle to the front, and windows in it as far up as they fit."""
        middle, half = (0.0, x1) if x0 == 0 else ((x0 + x1) / 2, (x1 - x0) / 2)
        ridge, back = eaves + half * pitch, front - deep
        start = middle if x0 == 0 else x0
        corners = [(start, eaves, front), (x1, eaves, front), (middle, ridge, front)]
        self.quad(corners, (0, 0, 1), WALL)
        small, y = cell * 0.86, eaves + cell * 0.10
        while True:
            room = 2 * half * (1 - (y + small * STOREY - eaves) / (half * pitch)) - small * 0.5
            count = int(room / small)
            if x0 == 0 and count % 2 == 0:
                count -= 1
            if count < 1:
                break
            reach = count * small / 2
            self.front(0.0 if x0 == 0 else middle - reach, middle + reach, front + 0.05, y, y + small * STOREY, small)
            y += small * STOREY
        for sign in (1, -1) if x0 > 0 else (1,):
            foot, low = middle + sign * (half + over), eaves - over * pitch
            self.quad([(foot, low, front + over), (foot, low, back), (middle, ridge, back), (middle, ridge, front + over)], (sign, 0.55, 0), ROOF)
            self.quad([(foot, low, front + over), (middle, ridge, front + over), (middle, ridge - over, front + over), (foot, low - over, front + over)], (0, 0, 1), TIMBER, PLAIN, 0.3)
            self.quad([(foot, low, back), (foot, low, front + over), (foot, low - over * 0.5, front + over), (foot, low - over * 0.5, back)], (sign, 0, 0), TIMBER, PLAIN, 0.3)
        return ridge

    def long_roof(self, x0, x1, front, deep, eaves, pitch: float = 1.9) -> tuple[float, float]:
        """A roof whose ridge runs along the house: the dark slope that dormers grow from."""
        middle, over = front - deep / 2, 0.5
        ridge = eaves + deep / 2 * pitch
        for sign in (1, -1):
            foot = middle + sign * (deep / 2 + over)
            self.quad([(x0, eaves - over * pitch, foot), (x1 + over, eaves - over * pitch, foot), (x1 + over, ridge, middle), (x0, ridge, middle)], (0, 0.55, sign), ROOF)
        self.quad([(x1, eaves, front), (x1, eaves, front - deep), (x1, ridge, middle)], (1, 0, 0), WALL, PLAIN, 0.85)
        return ridge, pitch

    def dormer(self, x, wide_cells, cell, front, eaves, pitch, share, deep) -> None:
        """A little house in the slope of a long roof, `share` of the way up."""
        rise = deep / 2 * pitch * share
        z, y = front - rise / pitch, eaves + rise
        half, tall = wide_cells * cell / 2, cell * STOREY
        self.front(x - half, x + half, z + 0.3, y, y + tall, cell)
        self.quad([(x - half, y - 0.8, z + 0.3), (x + half, y - 0.8, z + 0.3), (x + half, y, z + 0.3), (x - half, y, z + 0.3)], (0, 0, 1), WALL)
        for sign in (1, -1):
            self.quad([(x + sign * half, y - 0.8, z + 0.3), (x + sign * half, y + tall, z + 0.3), (x + sign * half, y + tall, z - tall / pitch)], (sign, 0, 0), WALL, PLAIN, 0.7)
        self.gable(x - half, x + half, z + 0.3, (tall + half * 1.8) / pitch + 1.0, y + tall, cell * 0.9, 1.8, 0.25)

    def bay(self, x0, x1, front, base, storeys, cells, out: float = 1.3) -> None:
        """A gabled house that grows out of a wall in mid-air and rests on nothing."""
        top, cell = self.band(x0, x1, front + out, out + 0.5, base, storeys, cells)
        self.quad([(x0, base, front + out), (x1, base, front + out), (x1, base - out * 1.5, front), (x0, base - out * 1.5, front)], (0, -0.6, 0.6), TIMBER, PLAIN, 0.3)
        self.gable(x0, x1, front + out, out + 3.0, top, cell, 1.8, 0.3)

    def chimney(self, x, z, base, top, wide, brood: int = 2) -> None:
        """Brick on brick; from its shoulders grow smaller ones, and from theirs smaller still."""
        deep = wide * 0.8
        self.box(x - wide / 2, x + wide / 2, base, top, z - deep / 2, z + deep / 2, BRICK)
        lip = wide * 0.09
        self.box(x - wide / 2 - lip, x + wide / 2 + lip, top - wide * 0.45, top - wide * 0.22, z - deep / 2 - lip, z + deep / 2 + lip, BRICK, 0.8)
        self.box(x - wide / 2 - lip, x + wide / 2 + lip, top, top + wide * 0.10, z - deep / 2 - lip, z + deep / 2 + lip, STONE, 0.6)
        if brood and wide > 0.5:
            for off, reach in ((-0.26, 1.9), (0.22, 1.35)):
                self.chimney(x + off * wide, z, top, top + wide * reach, wide * 0.36, brood - 1)


def _door(h: House, front: float, cell: float) -> None:
    """The one homely thing: a door as high as a door, five steps, two bushes clipped alike."""
    half, tall, edge, storey = 0.72, 2.45, cell / 2, cell * STOREY
    h.quad([(half, 0, front), (edge, 0, front), (edge, storey, front), (half, storey, front)], (0, 0, 1), WALL)
    h.quad([(0, tall, front), (half, tall, front), (half, storey, front), (0, storey, front)], (0, 0, 1), WALL)
    h.box(half, half + 0.16, 0, tall, front - 0.1, front + 0.09, TIMBER)
    h.box(0, half + 0.24, tall, tall + 0.20, front - 0.1, front + 0.16, TIMBER)
    h.quad([(0, tall + 0.2, front + 0.62), (half + 0.5, tall + 0.2, front + 0.62), (half + 0.5, tall + 0.55, front), (0, tall + 0.55, front)], (0, 0.8, 0.5), ROOF)
    # The leaf stands folded back against the hall, and in the hall there is light, nothing else.
    h.quad([(half, 0, front - 0.1), (half - 0.10, 0, front - 0.98), (half - 0.10, tall, front - 0.98), (half, tall, front - 0.1)], (-1, 0, 0), TIMBER, REVEAL, 0.55)
    back, wide = front - 8.0, 1.35
    h.quad([(0, 0.02, front + 0.05), (half, 0.02, front + 0.05), (wide, 0.02, back), (0, 0.02, back)], (0, 1, 0), STONE, HALL, 0.55)
    h.quad([(0, 2.7, front), (wide, 2.7, front), (wide, 2.7, back), (0, 2.7, back)], (0, -1, 0), WALL, HALL, 1.0)
    h.quad([(wide, 0, front - 0.02), (wide, 0, back), (wide, 2.7, back), (wide, 2.7, front - 0.02)], (-1, 0, 0), WALL, HALL, 0.8)
    h.quad([(0, 0, back), (wide, 0, back), (wide, 2.7, back), (0, 2.7, back)], (0, 0, 1), WALL, HALL, 1.0)
    for k in range(5):
        y, z, w = -0.17 * k, front + 0.05 + 0.42 * k, 1.35 + 0.26 * k
        h.quad([(0, y, z), (w, y, z), (w, y, z + 0.42), (0, y, z + 0.42)], (0, 1, 0), STONE)
        h.quad([(0, y, z + 0.42), (w, y, z + 0.42), (w, y - 0.17, z + 0.42), (0, y - 0.17, z + 0.42)], (0, 0, 1), STONE, PLAIN, 0.7)
        h.quad([(w, y, z), (w, y, z + 0.42), (w, y - 1.6, z + 0.42), (w, y - 1.6, z)], (1, 0, 0), STONE, PLAIN, 0.7)
    heart, sides = np.array([2.9, -0.85, front + 1.7]), 14
    h.box(heart[0] - 0.36, heart[0] + 0.36, -1.6, -0.32, heart[2] - 0.36, heart[2] + 0.36, STONE)
    turn = np.linspace(0, 2 * np.pi, sides + 1)
    outline = [(0.0, 0.52), (0.42, 0.66), (0.58, 1.0), (0.56, 1.42), (0.38, 1.78), (0.0, 1.92)]
    for (r0, y0), (r1, y1) in zip(outline, outline[1:]):
        for j in range(sides):
            ring = [heart + [np.cos(t) * r, y, np.sin(t) * r] for t, r, y in ((turn[j], r0, y0), (turn[j + 1], r0, y0), (turn[j + 1], r1, y1), (turn[j], r1, y1))]
            ring = ring[1:] if r0 == 0 else ring[:3] if r1 == 0 else ring
            mid = (turn[j] + turn[j + 1]) / 2
            h.quad(ring, (np.cos(mid), (r0 - r1) / max(y1 - y0, 0.1), np.sin(mid)), LEAF, PLAIN, 0.55 + 0.45 * y1 / 1.92)


def house() -> House:
    h = House()
    front = 9.6
    # The plinth goes down into whatever ground there is.
    for x0, x1, z, deep in ((0.95, 17, front, 33), (17, 37, 5.5, 27), (37, 50, 8.0, 24), (50, 54.5, 3.0, 45)):
        h.box(x0, x1 + 0.22, -5.0, 0.12, z - deep, z + 0.22, STONE, 0.75)
    # The wall behind the door. It is the same plain wall all the way; only smaller, and smaller.
    top, cell = h.band(0, 17, front, 32, 0, 6, 11, door=True)
    _door(h, front, cell)
    top, cell = h.band(0, 17, front, 32, top, 7, 13)
    top, cell = h.band(0, 17, front, 32, top, 8, 17)
    h.gable(0, 17, front, 32, top, cell, 1.75, 0.8)
    h.bay(0, 4.6, front, top - 5.0, 5, 5, 1.6)
    h.bay(0, 1.9, front + 1.6, top + 4.2, 4, 3, 0.9)
    h.bay(8.2, 14.2, front, 15.0, 3, 3)
    h.bay(9.6, 13.4, front, 34.0, 5, 3, 1.1)
    h.bay(4.4, 7.4, front, 43.5, 4, 3, 0.9)
    # Wings, each a house with houses in its roof.
    top, cell = h.band(17, 37, 5.5, 26, 0, 5, 7)
    top, cell = h.band(17, 37, 5.5, 26, top, 5, 8)
    top, cell = h.band(17, 37, 5.5, 26, top, 4, 10)
    _, pitch = h.long_roof(17, 37, 5.5, 26, top)
    for x in (19.6, 24.6, 29.6, 34.6):
        h.dormer(x, 2, 1.55, 5.5, top, pitch, 0.10, 26)
    for x in (22.1, 27.1, 32.1):
        h.dormer(x, 2, 1.25, 5.5, top, pitch, 0.40, 26)
    for x in (24.6, 29.6):
        h.dormer(x, 1, 1.1, 5.5, top, pitch, 0.66, 26)
    h.bay(22.6, 28.6, 5.5, 11.0, 4, 3)
    h.bay(30.6, 34.4, 5.5, 23.0, 4, 3, 1.0)
    top, cell = h.band(37, 50, 8.0, 23, 0, 4, 5)
    top, cell = h.band(37, 50, 8.0, 23, top, 5, 6)
    top, cell = h.band(37, 50, 8.0, 23, top, 5, 7)
    h.gable(37, 50, 8.0, 23, top, cell, 1.8, 0.6)
    h.bay(41.2, 45.8, 8.0, 9.0, 3, 3, 1.1)
    h.bay(38.6, 41.8, 8.0, 21.5, 3, 3, 0.9)
    top, cell = h.band(50, 54.5, 3.0, 20, 0, 6, 2)
    h.long_roof(50, 54.5, 3.0, 20, top, 1.7)
    # Behind these the next, and the next.
    for x0, x1, z, deep, base, storeys, cells, pitch in (
        (13, 27, -4.5, 16, 30, 25, 8, 1.9), (27, 39, -9.0, 12, 24, 20, 7, 1.8), (39, 49, -12.0, 9, 30, 17, 6, 1.8),
        (0, 13, 0.0, 21, 56, 22, 15, 1.9), (13, 21, -14.0, 7, 72, 16, 6, 1.9),
    ):
        top, cell = h.band(x0, x1, z, deep, base, storeys, cells)
        h.gable(x0, x1, z, deep, top, cell, pitch, 0.45)
    # Last of all one gable over everything, whose dark edge makes the whole of it, from afar, a
    # House again. Its small white windows are the last thing one can make out.
    top, cell = h.band(0, 51, -20.0, 25, 0, 38, 71)
    h.gable(0, 51, -20.0, 25, top, 1.2, 1.86, 1.5)
    h.bay(0, 3.4, 0.0, 88.0, 5, 5, 1.2)
    h.bay(7.0, 11.0, 0.0, 74.0, 6, 3, 1.0)
    h.bay(17.4, 22.6, -4.5, 58.0, 6, 3, 1.1)
    h.bay(30.8, 35.2, -9.0, 47.0, 5, 3, 1.0)
    h.bay(24.0, 28.0, -20.0, 84.0, 6, 3, 1.0)
    h.bay(38.5, 42.0, -20.0, 62.0, 5, 3, 0.9)
    for x, z, base, tip, wide in (
        (15.3, 3.0, 55, 74, 2.2), (6.2, -5.0, 70, 95, 1.8), (20.0, -7.5, 55, 71, 1.9), (28.4, -7.5, 55, 76, 2.6),
        (35.2, -7.5, 55, 68, 1.4), (43.5, -4.0, 40, 58, 1.7), (52.4, -7.0, 18, 40, 1.5), (47.0, -16.0, 50, 73, 1.3),
        (25.4, -12.0, 70, 93, 1.7), (12.0, -9.0, 92, 116, 1.7),
        # Along the great edge, unevenly, and the same on both sides.
        (48.4, -27.0, 60, 82, 2.4), (43.6, -24.0, 66, 84, 1.3), (37.0, -28.0, 78, 104, 3.0), (31.6, -24.5, 90, 105, 1.2),
        (25.8, -28.0, 98, 121, 2.2), (17.2, -26.0, 116, 133, 1.5), (9.4, -28.0, 130, 151, 2.4), (3.0, -25.0, 142, 158, 1.2),
    ):
        h.chimney(x, z, base, tip, wide)
    return h


def headland() -> Mesh:
    """A black cliff a kilometre long. The brow (y about 230) is the stage of the peerers."""
    noise = Noise(88)
    across, up = 150, 34
    u = np.linspace(-1, 1, across)
    v = np.linspace(0, 1, up)
    uu, vv = np.meshgrid(u, v)
    x = uu * 560
    bow = -170 * np.abs(uu) ** 2.2
    high = 228 * (1 - 0.55 * np.abs(uu) ** 3) + 14 * noise.fbm(x, x * 0 + 5, 160, 3, salt=1)
    wall = np.minimum(vv / 0.72, 1)
    y = -12 + (high + 12) * wall + np.where(vv > 0.72, 8 * np.sin((vv - 0.72) / 0.28 * np.pi / 2), 0)
    z = bow + 62 * (1 - wall) ** 1.6 - np.where(vv > 0.72, (vv - 0.72) / 0.28 * 330, 0)
    face_mask = 1 - smoothstep(0.70, 0.76, vv)
    pillars = noise.fbm(x, y * 0.12, 34, 4, "ridged", salt=2) * 15 + noise.fbm(x, y * 0.4, 11, 3, "ridged", salt=3) * 4
    ledges = noise.fbm(x * 0.3, y, 40, 3, "ridged", salt=4) * 8
    # The brow leans out over its own foot.
    z = z + (pillars + ledges) * face_mask + 34 * np.exp(-(((vv - 0.72) / 0.10) ** 2))
    y = y + noise.fbm(x, z, 45, 3, salt=6) * 7 * (1 - face_mask)
    pos = np.stack([x, y, z], -1).reshape(-1, 3)
    tri = []
    for i in range(up - 1):
        for j in range(across - 1):
            a = i * across + j
            tri += [(a, a + 1, a + across), (a + 1, a + across + 1, a + across)]
    tri = np.array(tri)
    normals = smooth_normals(pos, tri)
    if normals.reshape(up, across, 3)[10, 75, 2] < 0:
        tri, normals = tri[:, ::-1], -normals
    shade = np.clip(0.75 + (pillars + ledges) / 40, 0.3, 1).reshape(-1)
    colour = np.stack([shade, np.clip(pos[:, 1] / 230, 0, 1), np.full(len(pos), 0.5), np.zeros(len(pos))], 1)
    mesh = Mesh()
    mesh.add(pos, normals, pos[:, :2] / 10, colour, tri)
    return mesh


def peerer(seed: int, width: float, height: float, brow: float, horns: int) -> Mesh:
    """Only ever seen from below, against the dark, down to the shoulders: a wrong outline."""
    noise = Noise(seed)
    rng = np.random.default_rng(seed)
    rings, sides = 20, 22
    pos = []
    for i in range(rings):
        t = i / (rings - 1)
        r = width * (0.95 * np.sin(np.clip(t * 0.93 + 0.07, 0, 1) * np.pi) ** 0.55 * (1 - 0.35 * t) + brow * np.exp(-(((t - 0.62) / 0.10) ** 2)))
        for j in range(sides):
            a = 2 * np.pi * j / sides
            lump = 1 + 0.24 * float(noise.fbm(np.array([np.cos(a) * 3 + 9 + t * 3]), np.array([np.sin(a) * 3 + t * 5]), 1.7, 3, salt=2)[0])
            pos.append([np.cos(a) * r * lump, t * height, np.sin(a) * r * lump * 0.8 + height * 0.16 * t])
    pos = np.array(pos)
    tri = []
    for i in range(rings - 1):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            tri += [(a, a + sides, b), (b, a + sides, b + sides)]
    tri = np.array(tri)
    mesh = Mesh()
    mesh.add(pos, smooth_normals(pos, tri), np.zeros((len(pos), 2)), [0.8, 0.5, 0.5, 0], tri)
    from meshkit import tube

    for k in range(horns):
        a = rng.uniform(-1.2, 1.2) - np.pi / 2
        foot = np.array([np.sin(a * 2) * width * 0.5, height * 0.86, 0])
        way = np.array([np.sin(a * 2), 1.3, rng.normal(0, 0.3)])
        path = [foot, foot + way * height * 0.18, foot + way * height * 0.3 + [0, height * 0.12, 0]]
        tube(mesh, path, [width * 0.10, width * 0.06, width * 0.01], 6, [0.8, 1, 0.5, 0])
    return mesh


def main() -> None:
    work = pathlib.Path(sys.argv[1])
    great = house()
    kit = {
        "house_of_silence": great.lower,
        "house_of_silence_upper": great.upper,
        "headland": headland(),
        "peerer_a": peerer(1, 9.0, 21.0, 0.25, 0),
        "peerer_b": peerer(2, 6.5, 26.0, 0.10, 2),
        "peerer_c": peerer(3, 12.0, 17.0, 0.35, 3),
    }
    for name, mesh in kit.items():
        write_glb(work / f"{name}.glb", mesh.arrays(), name)
        print(f"{name}: {mesh.triangles} triangles")


if __name__ == "__main__":
    main()
