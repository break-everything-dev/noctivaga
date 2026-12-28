#!/usr/bin/env python3
"""Generate the House of Silence and the Headland From Which Strange Things Peer.

Usage: build_house.py WORK_DIR

The House faces +Z: long and low, two storeys under a deep roof, with many gables and too many
chimneys. It is a house that somebody in the days of sunlight might have loved. What is wrong
with it is only that it is perfect: one half is the exact mirror of the other. Vertex colour:
r shade, g material (see below), a light: 1 panes, 0.75 the hall, 0.3 reveals. UV is in metres;
on panes it starts at the corner of the window.
"""
import pathlib
import sys

import numpy as np

from meshkit import Mesh, smooth_normals, unit, write_glb
from region.noise import Noise, smoothstep


# Material ids in vertex green: the shader turns them into plaster, tiles, timber, brick, stone.
WALL, ROOF, TIMBER, BRICK, STONE, LEAF = 0.0, 0.2, 0.4, 0.6, 0.8, 1.0
PANE, ROOM, REVEAL = 1.0, 0.75, 0.3


class House:
    """Collects quads. Everything is written for x >= 0 and mirrored, so it cannot be uneven."""

    def __init__(self) -> None:
        self.mesh = Mesh()

    def quad(self, corners, outward, kind: float, light: float = 0.0, shade: float = 1.0, uv=None) -> None:
        for sign in (1, -1):
            points = [np.array([sign * c[0], c[1], c[2]], float) for c in corners]
            out = np.array([sign * outward[0], outward[1], outward[2]], float)
            normal = unit(np.cross(points[1] - points[0], points[2] - points[0]))
            order = [(0, 1, 2), (0, 2, 3)][: len(points) - 2]
            if normal @ out < 0:
                normal, order = -normal, [(i, k, j) for i, j, k in order]
            if uv is None:
                steep = abs(normal[1]) < 0.9
                along = [p[0] if abs(normal[2]) >= abs(normal[0]) else p[2] for p in points]
                rise = [p[1] / max(np.sqrt(1 - normal[1] ** 2), 0.3) if steep else p[2] for p in points]
                coords = np.stack([along, rise], 1)
            else:
                coords = np.array(uv, float)
            self.mesh.add(points, np.tile(normal, (len(points), 1)), coords, [shade, kind, 0.5, light], order)

    def box(self, x0, x1, y0, y1, z0, z1, kind: float, shade: float = 1.0) -> None:
        for corners, out in (
            ([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], (0, 0, 1)),
            ([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)], (0, 0, -1)),
            ([(x1, y0, z0), (x1, y0, z1), (x1, y1, z1), (x1, y1, z0)], (1, 0, 0)),
            ([(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)], (-1, 0, 0)),
            ([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], (0, 1, 0)),
        ):
            self.quad(corners, out, kind, 0.0, shade)

    def wall(self, a, b, low, high, outward, windows=(), door=None) -> None:
        """A wall from a to b, both (x, z). windows and door: (middle, sill, width, height)."""
        a, b = np.array(a, float), np.array(b, float)
        out = np.array([outward[0], 0, outward[1]], float)
        length = np.linalg.norm(b - a)
        way = (b - a) / length
        holes = [(u - w / 2, u + w / 2, v, v + h) for u, v, w, h in windows]
        gaps = [(door[0] - door[2] / 2, door[0] + door[2] / 2, door[1], door[1] + door[3])] if door else []
        # Openings may reach past the middle line; the mirror image takes over there.
        us = sorted({0.0, length, *(max(h[i], 0.0) for h in holes + gaps for i in (0, 1))})
        vs = sorted({low, high, *(h[i] for h in holes + gaps for i in (2, 3))})

        def at(u, v, sink=0.0):
            p = a + way * u
            return (p[0] - out[0] * sink, v, p[1] - out[2] * sink)

        for u0, u1 in zip(us, us[1:]):
            for v0, v1 in zip(vs, vs[1:]):
                middle = ((u0 + u1) / 2, (v0 + v1) / 2)
                if any(h[0] < middle[0] < h[1] and h[2] < middle[1] < h[3] for h in holes + gaps):
                    continue
                self.quad([at(u0, v0), at(u1, v0), at(u1, v1), at(u0, v1)], out, WALL)
        for u0, u1, v0, v1 in holes:
            self.window(at, out, way, u0, u1, v0, v1)

    def window(self, at, out, way, u0, u1, v0, v1) -> None:
        deep, rim = 0.16, 0.13
        w, h = u1 - u0, v1 - v0
        self.quad([at(u0, v0, deep), at(u1, v0, deep), at(u1, v1, deep), at(u0, v1, deep)], out, TIMBER, PANE, 1.0, [(0, 0), (w, 0), (w, h), (0, h)])
        side = (way[0], 0, way[1])
        for corners, facing in (
            ([at(u0, v0), at(u0, v0, deep), at(u0, v1, deep), at(u0, v1)], side),
            ([at(u1, v0), at(u1, v0, deep), at(u1, v1, deep), at(u1, v1)], tuple(-s for s in side)),
            ([at(u0, v0), at(u1, v0), at(u1, v0, deep), at(u0, v0, deep)], (0, 1, 0)),
            ([at(u0, v1), at(u1, v1), at(u1, v1, deep), at(u0, v1, deep)], (0, -1, 0)),
        ):
            self.quad(corners, facing, TIMBER, REVEAL)
        # White timber round it, a sill below, and a pair of shutters folded flat.
        for p, q, r, s in ((u0 - rim, u1 + rim, v1, v1 + rim), (u0 - rim, u0, v0, v1), (u1, u1 + rim, v0, v1), (u0 - rim - 0.08, u1 + rim + 0.08, v0 - rim, v0)):
            self.quad([at(p, r, -0.05), at(q, r, -0.05), at(q, s, -0.05), at(p, s, -0.05)], out, TIMBER)
        for p, q in ((u0 - rim - w * 0.42, u0 - rim - 0.03), (u1 + rim + 0.03, u1 + rim + w * 0.42)):
            self.quad([at(p, v0, -0.06), at(q, v0, -0.06), at(q, v1, -0.06), at(p, v1, -0.06)], out, TIMBER, 0.0, 0.42)

    def gable(self, middle, width, front, back, eaves, windows, door=None, attic=True) -> None:
        """A bay that comes forward from the house under a steep roof of its own."""
        x0, x1 = middle - width / 2, middle + width / 2
        ridge = eaves + width * 0.72
        self.wall((x0, front), (x1, front), -1.5, eaves, (0, 1), windows, door)
        self.quad([(x0, eaves, front), (x1, eaves, front), (middle, ridge, front)], (0, 0, 1), WALL)
        self.wall((x1, front), (x1, 7.0), -1.5, eaves, (1, 0))
        self.wall((x0, 7.0), (x0, front), -1.5, eaves, (-1, 0))
        over, drop = 0.55, 0.42
        for sign in (-1, 1):
            foot = middle + sign * (width / 2 + over)
            low = eaves - over * 1.44
            self.quad([(foot, low, front + over), (foot, low, back), (middle, ridge, back), (middle, ridge, front + over)], (sign, 0.7, 0), ROOF)
            # Barge boards: the white edge that draws every gable against the dark.
            self.quad([(foot, low, front + over), (middle, ridge, front + over), (middle, ridge - drop, front + over), (foot, low - drop, front + over)], (0, 0, 1), TIMBER)
            self.quad([(foot, low - 0.05, front + over), (foot, low - 0.05, front), (middle, ridge - 0.05, front), (middle, ridge - 0.05, front + over)], (-sign, -0.7, 0), TIMBER, 0.0, 0.6)
        if attic:
            size = width * 0.13
            y = eaves + width * 0.16
            face = lambda u, v, sink=0.0: (middle + u, v, front - sink)  # noqa: E731
            self.window(lambda u, v, sink=0.0: face(u, v, sink * 0.2 - 0.07), np.array([0, 0, 1.0]), np.array([1.0, 0.0]), -size, size, y, y + size * 2.3)

    def chimney(self, x, z, base, top, wide=1.15, deep=0.95) -> None:
        self.box(x - wide / 2, x + wide / 2, base, top, z - deep / 2, z + deep / 2, BRICK)
        self.box(x - wide / 2 - 0.12, x + wide / 2 + 0.12, top - 0.7, top - 0.42, z - deep / 2 - 0.12, z + deep / 2 + 0.12, BRICK)
        self.box(x - wide / 2 - 0.08, x + wide / 2 + 0.08, top, top + 0.16, z - deep / 2 - 0.08, z + deep / 2 + 0.08, STONE)
        for off in (-0.27, 0.27):
            self.box(x + off - 0.15, x + off + 0.15, top + 0.16, top + 0.95, z - 0.15, z + 0.15, BRICK, 0.8)


def house() -> Mesh:
    h = House()
    eaves, ridge = 6.3, 15.2
    low, up = (0.85, 1.35, 1.95), (3.95, 1.25, 1.55)
    # The long body, x from 0 outwards; mirrored, it is 45 m from end to end.
    h.wall((0.0, 7.0), (22.0, 7.0), -1.5, eaves, (0, 1), [(x, low[0], low[1], low[2]) for x in (5.6, 8.0, 14.6)] + [(x, up[0], up[1], up[2]) for x in (5.6, 8.0, 14.6)], (0.0, -1.5, 5.2, 5.2))
    h.wall((22.0, 7.0), (22.0, -7.0), -1.5, eaves, (1, 0), [(x, s[0], s[1], s[2]) for x in (3.2, 7.0, 10.8) for s in (low, up)])
    h.wall((22.0, -7.0), (0.0, -7.0), -1.5, eaves, (0, -1), [(x, s[0], s[1], s[2]) for x in (2.5, 6.5, 10.5, 14.5, 18.5) for s in (low, up)])
    h.quad([(22.0, eaves, 7.0), (22.0, eaves, -7.0), (22.0, ridge - 0.2, 0)], (1, 0, 0), WALL)
    for sign in (-1, 1):
        # A roof line that sags by a hand's breadth would be kind; this one is ruled.
        h.quad([(0, eaves - 0.9, sign * 7.7), (22.7, eaves - 0.9, sign * 7.7), (22.7, ridge, 0), (0, ridge, 0)], (0, 0.6, sign), ROOF)
        h.quad([(22.7, eaves - 0.9, sign * 7.7), (22.7, ridge, 0), (22.7, ridge - 0.45, 0), (22.7, eaves - 1.35, sign * 7.7)], (1, 0, 0), TIMBER)
    # Bays, large and small, and dormers in the roof between them.
    h.gable(18.2, 7.4, 10.4, 0.0, eaves, [(u, s[0], s[1], s[2]) for u in (2.1, 5.3) for s in (low, up)])
    h.gable(11.2, 5.0, 8.2, 0.5, eaves + 0.3, [(2.5, s[0], 1.7, s[2]) for s in (low, up)])
    for x in (5.6, 14.7):
        h.gable(x, 2.5, 6.0, 1.5, 8.6, [(1.25, 7.0, 1.05, 1.35)], attic=False)
    # The middle bay with the door. It is drawn for x >= 0 only by its own right half.
    door_w, door_h, front = 2.3, 3.3, 9.6
    h.wall((0.0, front), (3.7, front), -1.5, eaves + 0.6, (0, 1), [(2.45, low[0] + 0.2, 0.75, 1.7), (0.95, up[0] + 0.25, 1.1, 1.65), (2.65, up[0] + 0.25, 1.0, 1.65)], (0.0, -1.5, door_w, door_h + 1.5))
    h.wall((3.7, front), (3.7, 7.0), -1.5, eaves + 0.6, (1, 0))
    top = eaves + 0.6 + 7.4 * 0.74
    h.quad([(0, eaves + 0.6, front), (3.7, eaves + 0.6, front), (0, top, front)], (0, 0, 1), WALL)
    foot, low_y = 4.35, eaves + 0.6 - 0.95
    h.quad([(foot, low_y, front + 0.65), (foot, low_y, 0), (0, top, 0), (0, top, front + 0.65)], (1, 0.7, 0), ROOF)
    h.quad([(foot, low_y, front + 0.65), (0, top, front + 0.65), (0, top - 0.5, front + 0.65), (foot, low_y - 0.5, front + 0.65)], (0, 0, 1), TIMBER)
    h.window(lambda u, v, sink=0.0: (u, v, front - sink * 0.2 + 0.07), np.array([0, 0, 1.0]), np.array([1.0, 0.0]), -0.62, 0.62, eaves + 1.7, eaves + 3.4)
    # Door case, leaves folded back, and a hall where there is light and nothing else.
    half = door_w / 2
    h.box(half, half + 0.24, 0, door_h + 0.1, front - 0.05, front + 0.14, TIMBER)
    h.box(0, half + 0.42, door_h, door_h + 0.34, front - 0.05, front + 0.30, TIMBER)
    h.quad([(half, 0, front), (half - 0.12, 0, front - 1.12), (half - 0.12, door_h, front - 1.12), (half, door_h, front)], (-1, 0, 0), TIMBER, 0.0, 0.5)
    back = front - 9.0
    h.quad([(0, 0.02, front + 0.1), (half, 0.02, front + 0.1), (half + 1.2, 0.02, back), (0, 0.02, back)], (0, 1, 0), STONE, ROOM)
    h.quad([(0, 3.6, front), (half + 1.2, 3.6, front), (half + 1.2, 3.6, back), (0, 3.6, back)], (0, -1, 0), WALL, ROOM)
    h.quad([(half + 1.2, 0, front - 0.02), (half + 1.2, 0, back), (half + 1.2, 3.6, back), (half + 1.2, 3.6, front - 0.02)], (-1, 0, 0), WALL, ROOM)
    h.quad([(0, 0, back), (half + 1.2, 0, back), (half + 1.2, 3.6, back), (0, 3.6, back)], (0, 0, 1), WALL, PANE, 1.0, [(0.1125, 0.15)] * 4)
    for k in range(5):
        y, z, w = -0.17 * k, front + 0.1 + 0.42 * k, 1.75 + 0.32 * k
        h.quad([(0, y, z), (w, y, z), (w, y, z + 0.42), (0, y, z + 0.42)], (0, 1, 0), STONE)
        h.quad([(0, y, z + 0.42), (w, y, z + 0.42), (w, y - 0.17, z + 0.42), (0, y - 0.17, z + 0.42)], (0, 0, 1), STONE, 0.0, 0.7)
        h.quad([(w, y, z), (w, y, z + 0.42), (w, y - 0.9, z + 0.42), (w, y - 0.9, z)], (1, 0, 0), STONE, 0.0, 0.7)
    # Too many chimneys, and never any smoke.
    for x, z, height in ((2.4, 0.0, 18.8), (4.7, -3.4, 17.6), (8.4, 0.0, 19.4), (11.2, -3.4, 17.9), (13.6, 0.0, 18.8), (16.6, -3.4, 17.6), (18.2, 2.6, 18.2), (21.0, 0.0, 19.4)):
        h.chimney(x, z, 9.0, height)
    # Two clipped trees by the steps, alike to the leaf.
    for low_y, high_y, wide in ((0.0, 0.55, 0.42), (0.75, 1.55, 0.62), (1.55, 2.25, 0.44), (2.25, 2.8, 0.24)):
        kind = TIMBER if low_y == 0.0 else LEAF
        h.box(3.0 - wide, 3.0 + wide, low_y - 0.85, high_y - 0.85, front + 1.9 - wide, front + 1.9 + wide, kind, 0.75)
    return h.mesh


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
    kit = {
        "house_of_silence": house(),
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
