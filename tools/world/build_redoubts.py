#!/usr/bin/env python3
"""Generate the Great Redoubt and the Lesser Redoubt at their true size.

Usage: build_redoubts.py WORK_DIR

The Great Redoubt is five and one-quarter miles along each side and near eight miles high.
Only walls, ledges, ribs and corner pylons are geometry; the hundreds of thousands of
embrasures are drawn by embrasures.gdshader from UV, which is in metres: x along the face,
y up. Vertex colour: r occlusion, g height 0..1, b 1 where embrasures may be, a face 0..3 / 4.
"""
import pathlib
import sys

import numpy as np

from meshkit import Mesh, unit, write_glb


def plan(half: float, ribs: int, rib_width: float, rib_out: float, pylon: float, pylon_out: float):
    """Outline of one face seen from above: (along, outward, is_wall) from left corner to right corner."""
    points = [(-half - pylon_out, pylon_out), (-half + pylon, pylon_out), (-half + pylon, 0.0)]
    for i in range(ribs):
        centre = (-1 + 2 * (i + 1) / (ribs + 1)) * (half - pylon)
        points += [
            (centre - rib_width / 2, 0.0), (centre - rib_width / 2, rib_out),
            (centre + rib_width / 2, rib_out), (centre + rib_width / 2, 0.0),
        ]
    points += [(half - pylon, 0.0), (half - pylon, pylon_out), (half + pylon_out, pylon_out)]
    return np.array(points)


def quad(mesh: Mesh, corners, uv, colour, outward) -> None:
    corners = np.array(corners, float)
    normal = unit(np.cross(corners[1] - corners[0], corners[3] - corners[0]))
    order = [(0, 1, 2), (0, 2, 3)]
    if normal @ outward < 0:
        normal, order = -normal, [(0, 2, 1), (0, 3, 2)]
    mesh.add(corners, np.tile(normal, (4, 1)), uv, colour, order)


def pyramid(half: float, height: float, tiers, ribs: int, rib: tuple, pylon: tuple, first_window: float, crown: float) -> Mesh:
    """tiers: heights as fractions; ledge: how far each tier steps in, as a fraction of the half width."""
    mesh = Mesh()
    levels = np.array(tiers) * height
    ledge = 0.011 * half
    total_ledge = ledge * (len(levels) - 2)
    slope = (half - crown - total_ledge) / (levels[-1])
    width = half
    for low, high in zip(levels, levels[1:]):
        top = width - slope * (high - low)
        shrink = lambda w: 0.35 + 0.65 * w / half  # noqa: E731
        a = plan(width, ribs, rib[0] * shrink(width), rib[1] * shrink(width), pylon[0] * shrink(width), pylon[1] * shrink(width))
        b = plan(top, ribs, rib[0] * shrink(top), rib[1] * shrink(top), pylon[0] * shrink(top), pylon[1] * shrink(top))
        inner = max(top - ledge, crown * 0.5)
        for face in range(4):
            angle = face * np.pi / 2
            out, along = np.array([np.sin(angle), 0, -np.cos(angle)]), np.array([np.cos(angle), 0, np.sin(angle)])

            def at(p, w, y):
                return along * p[0] + out * (w + p[1]) + np.array([0, y, 0])

            for i in range(len(a) - 1):
                level = abs(a[i][1] - a[i + 1][1]) < 1e-6
                recess = level and a[i][1] < 1e-6
                corners = [at(a[i], width, low), at(a[i + 1], width, low), at(b[i + 1], top, high), at(b[i], top, high)]
                uv = [(a[i][0], low), (a[i + 1][0], low), (b[i + 1][0], high), (b[i][0], high)]
                wall = 1.0 if recess and high > first_window else 0.0
                shade = (0.62 if recess else 1.0) if level else 0.7
                colour = [
                    [shade * 0.8, low / height, wall, face / 4], [shade * 0.8, low / height, wall, face / 4],
                    [shade, high / height, wall, face / 4], [shade, high / height, wall, face / 4],
                ]
                side = out if level else along * np.sign(a[i + 1][1] - a[i][1]) * -1
                quad(mesh, corners, uv, colour, side)
                # The lip above: the ledge as seen from the next tier.
                if level:
                    corners = [at(b[i], top, high), at(b[i + 1], top, high), along * b[i + 1][0] + out * inner + [0, high, 0], along * b[i][0] + out * inner + [0, high, 0]]
                    quad(mesh, corners, [(b[i][0], high), (b[i + 1][0], high), (b[i + 1][0], high), (b[i][0], high)], [1, high / height, 0, face / 4], np.array([0, 1.0, 0]))
        width = inner
    _tower(mesh, width, levels[-1], height)
    return mesh


def _tower(mesh: Mesh, half: float, low: float, high: float) -> None:
    """The Tower of Observation: a slim eight-sided shaft with a wider lantern under a point."""
    sides = 8
    turn = np.linspace(0, 2 * np.pi, sides + 1) + np.pi / sides
    rise = high - low
    sections = [(1.0, 0.0), (0.62, 0.10), (0.42, 0.62), (0.70, 0.66), (0.74, 0.76), (0.30, 0.82), (0.03, 1.0)]
    for (r0, t0), (r1, t1) in zip(sections, sections[1:]):
        lit = 1.0 if 0.63 < t0 < 0.70 else 0.0
        for j in range(sides):
            p = [
                np.array([np.cos(turn[k]) * half * r, low + rise * t, np.sin(turn[k]) * half * r])
                for k, r, t in ((j, r0, t0), (j + 1, r0, t0), (j + 1, r1, t1), (j, r1, t1))
            ]
            middle = (turn[j] + turn[j + 1]) / 2
            uv = [(j * half, low + rise * t0), ((j + 1) * half, low + rise * t0), ((j + 1) * half, low + rise * t1), (j * half, low + rise * t1)]
            quad(mesh, p, uv, [1.0, 0.99, lit, 0.0], np.array([np.cos(middle), 0.05, np.sin(middle)]))


def main() -> None:
    work = pathlib.Path(sys.argv[1])
    great = pyramid(
        half=4225.0, height=12900.0,
        tiers=[0, 0.062, 0.15, 0.24, 0.33, 0.42, 0.51, 0.595, 0.675, 0.75, 0.82, 0.88, 0.93, 0.965],
        ribs=9, rib=(150.0, 48.0), pylon=(340.0, 90.0), first_window=800.0, crown=88.0,
    )
    lesser = pyramid(
        half=560.0, height=1610.0, tiers=[0, 0.09, 0.22, 0.36, 0.50, 0.64, 0.77, 0.88, 0.95],
        ribs=5, rib=(30.0, 11.0), pylon=(64.0, 20.0), first_window=100.0, crown=22.0,
    )
    for name, mesh in {"great_redoubt": great, "lesser_redoubt": lesser}.items():
        arrays = mesh.arrays()
        write_glb(work / f"{name}.glb", arrays, name)
        print(f"{name}: {mesh.triangles} triangles, size {np.ptp(arrays['pos'], axis=0).round()}")


if __name__ == "__main__":
    main()
