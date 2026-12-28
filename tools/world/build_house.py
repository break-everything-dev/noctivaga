#!/usr/bin/env python3
"""Generate the House of Silence and the Headland From Which Strange Things Peer.

Usage: build_house.py WORK_DIR

The House faces +Z. It is a plain house made by something that had only been told of houses:
far too tall, every window alike, the walls leaning out a little as they rise, and on each
side the same house again, smaller, and again, as if it had been said three times. Vertex colour:
r occlusion, g height 0..1, a 1 on panes and inside the door, where it is lit.
UV on walls is in metres.
"""
import pathlib
import sys

import numpy as np

from meshkit import Mesh, smooth_normals, unit, write_glb
from region.noise import Noise, smoothstep


def face(mesh: Mesh, corners, colour, flip_to) -> None:
    corners = np.array(corners, float)
    normal = unit(np.cross(corners[1] - corners[0], corners[2] - corners[0]))
    order = [(0, 1, 2), (0, 2, 3)][: len(corners) - 2]
    if normal @ np.array(flip_to, float) < 0:
        normal, order = -normal, [(a, c, b) for a, b, c in order]
    colour = np.array(colour, float)
    if colour.ndim == 1:
        colour = np.tile(colour, (len(corners), 1))
    along = corners[:, 0] * abs(normal[2]) + corners[:, 2] * abs(normal[0]) + corners[:, 0] * abs(normal[1])
    uv = np.stack([along, corners[:, 1] * (1 - abs(normal[1])) + corners[:, 2] * abs(normal[1])], 1)
    mesh.add(corners, np.tile(normal, (len(corners), 1)), uv, colour, order)


class House:
    TALL = 74.0

    def __init__(self) -> None:
        self.mesh = Mesh()

    def lean(self, x, y, z):
        """Walls open outwards by a hand's breadth in every storey: it looms, and nobody knows why."""
        out = 1 + 0.055 * (max(y, 0) / self.TALL) ** 1.4
        return (x * out, y, z * out)

    def wall(self, a, b, low, high, outward, windows) -> None:
        """A wall from a to b (x, z), cut into window bays. windows: (bay width, sill list, w, h)."""
        a, b, outward = np.array(a, float), np.array(b, float), np.array(outward, float)
        length = np.linalg.norm(b - a)
        way = (b - a) / length
        bay, sills, w, h = windows
        count = max(int(length / bay), 1)
        us = [0.0]
        for i in range(count):
            middle = length * (i + 0.5) / count
            us += [middle - w / 2, middle + w / 2]
        us.append(length)
        vs = [low]
        for sill in sills:
            if low + 1 < sill and sill + h < high - 1:
                vs += [sill, sill + h]
        vs.append(high)

        def at(u, v, sink=0.0):
            p = a + way * u - outward * sink
            return self.lean(p[0], v, p[1])

        out3 = np.array([outward[0], 0, outward[1]])
        for i in range(len(us) - 1):
            for j in range(len(vs) - 1):
                pane = i % 2 == 1 and j % 2 == 1
                if not pane:
                    colour = [[1, v / self.TALL, 0.5, 0] for v in (vs[j], vs[j], vs[j + 1], vs[j + 1])]
                    face(self.mesh, [at(us[i], vs[j]), at(us[i + 1], vs[j]), at(us[i + 1], vs[j + 1]), at(us[i], vs[j + 1])], colour, out3)
                    continue
                deep = 0.7
                u0, u1, v0, v1 = us[i], us[i + 1], vs[j], vs[j + 1]
                face(self.mesh, [at(u0, v0, deep), at(u1, v0, deep), at(u1, v1, deep), at(u0, v1, deep)], [1, v0 / self.TALL, 0.5, 1], out3)
                way3 = np.array([way[0], 0, way[1]])
                for quad, side in (
                    ([at(u0, v0), at(u0, v0, deep), at(u0, v1, deep), at(u0, v1)], way3),
                    ([at(u1, v0), at(u1, v0, deep), at(u1, v1, deep), at(u1, v1)], -way3),
                    ([at(u0, v0), at(u1, v0), at(u1, v0, deep), at(u0, v0, deep)], [0, 1, 0]),
                    ([at(u0, v1), at(u1, v1), at(u1, v1, deep), at(u0, v1, deep)], [0, -1, 0]),
                ):
                    face(self.mesh, quad, [0.9, v0 / self.TALL, 0.5, 0.35], side)

    def roof(self, x0, x1, z0, z1, eaves, ridge, along_x: bool) -> None:
        over = 0.03 * (x1 - x0)
        x0, x1, z0, z1 = x0 - over, x1 + over, z0 - over, z1 + over
        low = eaves - 1.0
        dark = [0.8, eaves / self.TALL, 0.3, 0]
        if along_x:
            mid = (z0 + z1) / 2
            for z, out in ((z1, 1), (z0, -1)):
                face(self.mesh, [self.lean(x0, low, z), self.lean(x1, low, z), self.lean(x1, ridge, mid), self.lean(x0, ridge, mid)], dark, [0, 0.5, out])
            for x, out in ((x0 + over, -1), (x1 - over, 1)):
                face(self.mesh, [self.lean(x, eaves, z0 + over), self.lean(x, eaves, z1 - over), self.lean(x, ridge - 1.5, mid)], [0.95, 0.9, 0.5, 0], [out, 0, 0])
        else:
            mid = (x0 + x1) / 2
            for x, out in ((x1, 1), (x0, -1)):
                face(self.mesh, [self.lean(x, low, z0), self.lean(x, low, z1), self.lean(mid, ridge, z1), self.lean(mid, ridge, z0)], dark, [out, 0.5, 0])
            for z, out in ((z0 + over, -1), (z1 - over, 1)):
                face(self.mesh, [self.lean(x0 + over, eaves, z), self.lean(x1 - over, eaves, z), self.lean(mid, ridge - 1.5, z)], [0.95, 0.9, 0.5, 0], [0, 0, out])


def house() -> Mesh:
    h = House()
    storeys = [5.0, 15.0, 25.0, 35.0, 45.0]
    # The great gable. Its front wall leaves room for the door.
    side = (5.4, storeys, 1.6, 6.2)
    h.wall((-4.2 - 15.8, 20), (-4.2, 20), -4, 17, (0, 1), (5.4, storeys[:1], 1.6, 6.2))
    h.wall((4.2, 20), (20, 20), -4, 17, (0, 1), (5.4, storeys[:1], 1.6, 6.2))
    h.wall((-20, 20), (20, 20), 17, 56, (0, 1), (5.4, [25.0, 35.0, 45.0], 1.6, 6.2))
    h.wall((20, -18), (-20, -18), -4, 56, (0, -1), side)
    h.wall((20, 20), (20, -18), -4, 56, (1, 0), side)
    h.wall((-20, -18), (-20, 20), -4, 56, (-1, 0), side)
    h.roof(-20, 20, -18, 20, 56, 104, False)
    for scale, middle, front in ((0.62, 31.0, 12.0), (0.385, 49.5, 5.0)):
        for sign in (-1, 1):
            x0, x1 = sorted((sign * (middle - 20 * scale), sign * (middle + 20 * scale)))
            spec = (5.4 * scale, [s * scale for s in storeys], 1.6 * scale, 6.2 * scale)
            back, high = front - 38 * scale, 56 * scale
            h.wall((x0, front), (x1, front), -4, high, (0, 1), spec)
            h.wall((x1, back), (x0, back), -4, high, (0, -1), spec)
            h.wall((x1, front), (x1, back), -4, high, (1, 0), spec)
            h.wall((x0, back), (x0, front), -4, high, (-1, 0), spec)
            h.roof(x0, x1, back, front, high, 104 * scale, False)
    m = h.mesh
    # The hall inside: longer than the house is deep, lit from nowhere, with doorways nobody leaves.
    lit, dim = [1, 0.1, 0.5, 0.75], [0.8, 0.1, 0.5, 0.45]
    x, top, back, front = 4.2, 15.5, -90.0, 20.0
    face(m, [h.lean(-x, top, front), h.lean(x, top, front), h.lean(x, 17, front), h.lean(-x, 17, front)], [0.7, 0.2, 0.5, 0], [0, 0, 1])
    face(m, [(-x, 0, front), (x, 0, front), (x, 0, back), (-x, 0, back)], [lit, lit, dim, dim], [0, 1, 0])
    face(m, [(-x, top, front), (x, top, front), (x, top, back), (-x, top, back)], [lit, lit, dim, dim], [0, -1, 0])
    face(m, [(-x, 0, back), (x, 0, back), (x, top, back), (-x, top, back)], [1, 0.1, 0.5, 1], [0, 0, 1])
    bays = np.linspace(front, back, 12)
    for side in (-1, 1):
        for i in range(11):
            z0, z1 = bays[i], bays[i + 1]
            glow = 0.75 - 0.3 * i / 11
            wide = (z0 - z1) * 0.22
            mid = (z0 + z1) / 2
            for p, q in ((z0, mid + wide), (mid - wide, z1)):
                face(m, [(side * x, 0, p), (side * x, 0, q), (side * x, top, q), (side * x, top, p)], [0.9, 0.1, 0.5, glow], [-side, 0, 0])
            face(m, [(side * x, 9.5, mid + wide), (side * x, 9.5, mid - wide), (side * x, top, mid - wide), (side * x, top, mid + wide)], [0.9, 0.1, 0.5, glow], [-side, 0, 0])
            face(m, [(side * (x + 1.6), 0, mid + wide), (side * (x + 1.6), 0, mid - wide), (side * (x + 1.6), 9.5, mid - wide), (side * (x + 1.6), 9.5, mid + wide)], [0.3, 0.1, 0.5, 0.03], [-side, 0, 0])
        # Doors stand open for ever, folded back against the wall.
        hinge = np.array([side * x, 0, front + 0.05])
        swing = np.array([side * 0.985, 0, 0.17])
        leaf = [hinge, hinge + swing * 4.0, hinge + swing * 4.0 + [0, 15.3, 0], hinge + [0, 15.3, 0]]
        face(m, leaf, [0.75, 0.1, 0.2, 0], [0, 0, 1])
    for k in range(6):
        y, z, w = -0.32 * k, front + 1.3 * k, 6.2 + k * 1.1
        face(m, [(-w, y, z), (w, y, z), (w, y, z + 1.3), (-w, y, z + 1.3)], [0.95, 0.02, 0.5, 0], [0, 1, 0])
        face(m, [(-w, y, z + 1.3), (w, y, z + 1.3), (w, y - 0.32, z + 1.3), (-w, y - 0.32, z + 1.3)], [0.7, 0.02, 0.5, 0], [0, 0, 1])
    return m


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
