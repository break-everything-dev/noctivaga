#!/usr/bin/env python3
"""Generate the small things that are seen in thousands: people with lamps, shells, shingle.

Usage: build_people.py WORK_DIR

person: vertex g = how much the lamp lights this part, a = 1 on the lamp itself.
"""
import pathlib
import sys

import numpy as np

from meshkit import Mesh, smooth_normals, tube, write_glb


def person(sides: int, full: bool) -> Mesh:
    mesh = Mesh()
    if full:
        path = [[0, 0, 0], [0, 0.50, 0.01], [0, 0.98, 0.02], [0, 1.22, 0.02], [0, 1.40, 0.02], [0, 1.47, 0.03]]
        tube(mesh, path, [0.21, 0.165, 0.125, 0.155, 0.175, 0.06], sides, [[0.35, 0, 0.5, 0], [0.6, 0, 0.5, 0], [0.85, 0.35, 0.5, 0], [1, 0.9, 0.5, 0], [1, 0.8, 0.5, 0], [1, 0.8, 0.5, 0]], cap=False)
        tube(mesh, [[0, 1.44, 0.03], [0, 1.52, 0.05], [0, 1.60, 0.055], [0, 1.69, 0.04], [0, 1.74, 0.02]], [0.048, 0.062, 0.098, 0.092, 0.03], sides, [1, 1.0, 1.0, 0], cap=False)
        for side in (-1, 1):
            tube(mesh, [[side * 0.185, 1.36, 0.02], [side * 0.215, 1.08, 0.07], [side * 0.05, 1.14, 0.24]], [0.055, 0.045, 0.03], 4, [[1, 1, 0.5, 0], [1, 1, 0.5, 0], [1, 1, 1.0, 0]], cap=False)
    else:
        tube(mesh, [[0, 0, 0], [0, 1.1, 0.02], [0, 1.45, 0.04], [0, 1.72, 0.05]], [0.20, 0.13, 0.17, 0.08], 4, [[0.5, 0, 0.5, 0], [0.9, 0.6, 0.5, 0], [1, 1, 0.5, 0], [1, 1, 0.5, 0]], cap=False)
    heart, r = np.array([0, 1.22, 0.26]), 0.045
    pos = heart + r * np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], float)
    tri = [(0, 2, 4), (4, 2, 1), (1, 2, 5), (5, 2, 0), (4, 3, 0), (1, 3, 4), (5, 3, 1), (0, 3, 5)]
    mesh.add(pos, pos - heart, np.zeros((6, 2)), [1, 1, 0.5, 1], tri)
    return mesh


def shell(seed: int, spiral: bool) -> Mesh:
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    if spiral:
        t = np.linspace(0, 1, 30)
        turn = t * 2 * np.pi * 2.6
        reach = 0.42 * (1 - t) ** 1.3 + 0.02
        path = np.stack([np.cos(turn) * reach, 0.20 + (1 - t) * 0.02 + t * 0.26, np.sin(turn) * reach], 1)
        tube(mesh, path, 0.22 * (1 - t) ** 1.1 + 0.012, 8, np.stack([0.55 + 0.45 * np.sin(t * 60) ** 2, 0 * t, 0 * t + rng.random(), 0 * t], 1), cap=True)
        return mesh
    rings, ribs = 9, 28
    pos, col, tri = [], [], []
    for i in range(rings):
        r = i / (rings - 1)
        for j in range(ribs + 1):
            a = np.pi * (0.06 + 0.88 * j / ribs)
            fan = r * (0.5 + 0.03 * (j % 2))
            pos.append([np.cos(a) * fan, 0.05 + 0.24 * np.sin(r * np.pi * 0.62) * (1 + 0.08 * (j % 2)), np.sin(a) * fan - 0.2])
            col.append([0.55 + 0.45 * (j % 2), 0, 0.5, 0])
    for i in range(rings - 1):
        for j in range(ribs):
            a = i * (ribs + 1) + j
            tri += [(a, a + ribs + 1, a + 1), (a + 1, a + ribs + 1, a + ribs + 2)]
    pos, tri = np.array(pos), np.array(tri)
    normals = smooth_normals(pos, tri)
    if normals[:, 1].mean() < 0:
        tri, normals = tri[:, ::-1], -normals
    under = tri[:, ::-1]
    mesh.add(pos, normals, pos[:, [0, 2]], np.array(col), tri)
    mesh.add(pos - normals * 0.012, -normals, pos[:, [0, 2]], np.array(col) * [0.5, 1, 1, 1], under)
    return mesh


def stele(seed: int, wide: float, tall: float, thick: float) -> Mesh:
    """A Tablet of Memory: a slab with a soft shoulder, leaning as old stones do."""
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    s = np.linspace(-1, 1, 11)
    top = tall * (1 - 0.16 * np.abs(s) ** 2.6)
    lean = rng.normal(0, 0.03, 2)
    front = np.concatenate([np.stack([s * wide / 2, np.full(11, -0.2), np.zeros(11)], 1), np.stack([s * wide / 2 * 0.95, top, np.zeros(11)], 1)])
    front[:, 0] += lean[0] * front[:, 1]
    front[:, 2] += lean[1] * front[:, 1]
    colour = np.concatenate([np.tile([0.5, 0, 0.5, 0], (11, 1)), np.tile([1.0, 0, 0.5, 0], (11, 1))])
    tri = np.array([t for j in range(10) for t in ((j, j + 1, j + 11), (j + 1, j + 12, j + 11))])
    for z, sign in ((thick / 2, 1), (-thick / 2, -1)):
        mesh.add(front + [0, 0, z], np.tile([0, 0, sign], (22, 1)), front[:, :2], colour, tri if sign > 0 else tri[:, ::-1])
    rim = np.concatenate([front[:1], front[11:], front[10:11]])
    for a, b in zip(rim, rim[1:]):
        quad = np.array([a + [0, 0, thick / 2], b + [0, 0, thick / 2], b - [0, 0, thick / 2], a - [0, 0, thick / 2]])
        way = b - a
        normal = np.array([-way[1], way[0], 0]) / max(np.linalg.norm(way), 1e-6)
        mesh.add(quad, np.tile(normal, (4, 1)), quad[:, :2], [0.95, 0, 0.5, 0], [(0, 2, 1), (0, 3, 2)] if np.cross(quad[1] - quad[0], quad[2] - quad[0]) @ normal < 0 else [(0, 1, 2), (0, 2, 3)])
    return mesh


def main() -> None:
    work = pathlib.Path(sys.argv[1])
    kit = {
        "people/person": person(6, True), "people/person_far": person(3, False),
        "scatter/shell_a": shell(1, False), "scatter/shell_b": shell(2, True),
        "scatter/stele_a": stele(3, 0.8, 1.5, 0.16), "scatter/stele_b": stele(4, 1.1, 2.3, 0.24),
    }
    for name, mesh in kit.items():
        write_glb(work / f"{name}.glb", mesh.arrays(), name.split("/")[-1])
        print(f"{name}: {mesh.triangles} triangles")


if __name__ == "__main__":
    main()
