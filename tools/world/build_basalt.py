#!/usr/bin/env python3
"""Generate the basalt of the Night Land: column clusters, stumps, and teeth that lean over the way.

Usage: build_basalt.py WORK_DIR

Vertex colour: r occlusion, g height along the piece, b random per column, a unused.
"""
import pathlib
import sys

import numpy as np

from meshkit import Mesh, smooth_normals, unit, write_glb
from region.noise import Noise


def column(mesh: Mesh, foot, axis, radius: float, height: float, rng, sides: int = 6, breaks: int = 3) -> None:
    """One prism, slightly irregular, cut into drums that have shifted against each other."""
    axis = unit(np.asarray(axis, float))
    side = unit(np.cross(axis, [0.2, 0.05, 1.0]))
    up = np.cross(side, axis)
    turn = np.sort(np.linspace(0, 2 * np.pi, sides, endpoint=False) + rng.uniform(-0.16, 0.16, sides)) + rng.uniform(0, 6)
    reach = radius * rng.uniform(0.86, 1.12, sides)
    cuts = np.concatenate([[0], np.sort(rng.uniform(0.15, 0.95, breaks)), [1]]) * height
    tone = rng.random()
    tilt = rng.normal(0, 0.10, 2)
    for low, high in zip(cuts, cuts[1:]):
        shift = (side * rng.normal(0, 0.03) + up * rng.normal(0, 0.03)) * radius
        last = high == cuts[-1]
        ring = np.cos(turn)[:, None] * side + np.sin(turn)[:, None] * up
        shrink = 0.965 if not last else 1.0
        a = foot + shift + ring * reach[:, None] + axis * low
        lean = (ring @ side) * tilt[0] + (ring @ up) * tilt[1] if last else np.zeros(sides)
        b = foot + shift + ring * reach[:, None] * shrink + axis * high + axis * (lean * radius)[:, None]
        for j in range(sides):
            k = (j + 1) % sides
            quad = np.array([a[j], a[k], b[k], b[j]])
            normal = unit(ring[j] + ring[k])
            h = np.array([low, low, high, high]) / height
            colours = np.stack([0.45 + 0.55 * h, h, np.full(4, tone), np.zeros(4)], 1)
            order = [(0, 2, 1), (0, 3, 2)]
            if np.cross(quad[2] - quad[0], quad[1] - quad[0]) @ normal < 0:
                order = [(0, 1, 2), (0, 2, 3)]
            mesh.add(quad, np.tile(normal, (4, 1)), np.zeros((4, 2)), colours, order)
        cap = np.vstack([b, b.mean(0)])
        colours = np.tile([1.0, high / height, tone, 0.0], (sides + 1, 1))
        order = [(sides, j, (j + 1) % sides) for j in range(sides)]
        if np.cross(b[0] - cap[-1], b[1] - cap[-1]) @ axis < 0:
            order = [(p, r, q) for p, q, r in order]
        mesh.add(cap, np.tile(axis, (sides + 1, 1)), np.zeros((sides + 1, 2)), colours, order)


def cluster(seed: int, rows: int, radius: float, tallest: float, lean: float, falloff: float) -> Mesh:
    rng = np.random.default_rng(seed)
    noise = Noise(seed)
    mesh = Mesh()
    pitch = radius * 1.78
    aim = rng.uniform(0, 2 * np.pi)
    tilt = np.array([np.cos(aim) * lean, 1.0, np.sin(aim) * lean])
    for i in range(-rows, rows + 1):
        for j in range(-rows, rows + 1):
            x, z = (i + (j % 2) * 0.5) * pitch, j * pitch * 0.87
            d = np.hypot(x, z) / (rows * pitch)
            ragged = float(noise.value(np.array([x + 40.0]), np.array([z + 40.0]), pitch * 2.6)[0])
            if d + ragged * 0.25 > 1.0:
                continue
            height = tallest * (np.clip(1 - d, 0, 1) ** falloff) * (0.72 + 0.5 * ragged + rng.uniform(-0.12, 0.12))
            if height < radius * 0.7:
                continue
            foot = np.array([x, -radius * 1.2, z]) + rng.normal(0, 0.05, 3) * radius
            column(mesh, foot, tilt + rng.normal(0, 0.012, 3), radius * rng.uniform(0.92, 1.04), height + radius * 1.2, rng)
    return mesh


def tooth(seed: int, height: float, width: float, curl: float) -> Mesh:
    """A single fang of glassy rock: fluted, bent, broken at the tip."""
    rng = np.random.default_rng(seed)
    noise = Noise(seed)
    rings, sides = 26, 22
    t = np.linspace(0, 1, rings)
    aim = rng.uniform(0, 2 * np.pi)
    bend = curl * height * t**2.2
    centre = np.stack([np.cos(aim) * bend, t * height * (1 - 0.16 * curl * t), np.sin(aim) * bend], 1)
    angle = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    flutes = np.abs(np.sin(angle * 3.5 + rng.uniform(0, 6))) ** 0.6 * 0.18
    pos, colour = [], []
    for i in range(rings):
        r = width * ((1 - t[i]) ** 0.72 * 0.94 + 0.06) * (1 + 0.45 * np.exp(-t[i] * 14))
        wob = noise.fbm(np.cos(angle) * 2 + 9, np.sin(angle) * 2 + t[i] * 6 + 9, 1.6, 4, "ridged", salt=2)
        rr = r * (1 + wob * 0.24 - flutes)
        flat = 0.68 + 0.1 * np.sin(t[i] * 5)
        ring = np.stack([np.cos(angle) * rr, np.zeros(sides), np.sin(angle) * rr * flat], 1)
        pos.append(centre[i] + ring)
        colour.append(np.stack([np.clip(0.35 + t[i] * 1.6 - flutes, 0, 1), np.full(sides, t[i]), np.full(sides, 0.5), np.zeros(sides)], 1))
    pos = np.concatenate(pos + [centre[-1:] + [0, width * 0.1, 0]])
    pos[:, 1] -= height * 0.05
    colour = np.concatenate(colour + [np.array([[1, 1, 0.5, 0]])])
    tri = []
    for i in range(rings - 1):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            tri += [(a, a + sides, b), (b, a + sides, b + sides)]
    top, last = len(pos) - 1, (rings - 1) * sides
    tri += [(last + j, top, last + (j + 1) % sides) for j in range(sides)]
    tri = np.array(tri)
    mesh = Mesh()
    mesh.add(pos, smooth_normals(pos, tri), np.zeros((len(pos), 2)), colour, tri)
    return mesh


def main() -> None:
    work = pathlib.Path(sys.argv[1])
    kit = {
        "basalt_a": cluster(61, 4, 0.55, 7.5, 0.10, 0.85),
        "basalt_b": cluster(62, 5, 0.60, 4.0, 0.22, 0.55),
        "basalt_c": cluster(63, 3, 0.42, 2.0, 0.05, 0.35),
        "tooth_a": tooth(71, 14.0, 2.6, 0.30),
        "tooth_b": tooth(72, 9.0, 2.2, 0.12),
        "tooth_c": tooth(73, 22.0, 3.4, 0.45),
    }
    for name, mesh in kit.items():
        write_glb(work / f"{name}.glb", mesh.arrays(), name)
        print(f"{name}: {mesh.triangles} triangles")


if __name__ == "__main__":
    main()
