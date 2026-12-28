#!/usr/bin/env python3
"""Generate the plants, crystals and bones of the scatter kit.

Usage: build_plants.py REPO_ROOT WORK_DIR

Writes WORK_DIR/<name>.glb (then meshes_to_res.gd makes them game resources) and
the sprig atlas assets/models/scatter/moss_sprigs.webp. Everything is seeded, so
the same command always gives the same files.
"""
import pathlib
import sys

import cv2
import numpy as np
from PIL import Image

from meshkit import Mesh, ribbon, smooth_normals, tube, unit, write_glb

UP = np.array([0.0, 1.0, 0.0])


def sprig_atlas(target: pathlib.Path) -> None:
    """Four lichen sprigs side by side: r = shade, g = root-to-tip, a = coverage."""
    rng = np.random.default_rng(7)
    cell, scale = 256, 4
    sheet = np.zeros((512, cell * 4, 4), np.uint8)
    for column in range(4):
        shade = np.zeros((512 * scale, cell * scale), np.uint8)
        alpha = np.zeros_like(shade)

        def curl(point, heading, length, width, tone, depth):
            steps = (20, 11, 7, 5)[depth]
            bend = rng.normal(0, 0.05 + 0.06 * depth)
            for step in range(steps):
                heading += bend + rng.normal(0, 0.16)
                ahead = point + np.array([np.sin(heading), -np.cos(heading)]) * length / steps
                if not (12 < ahead[0] < cell * scale - 12 and 8 < ahead[1] < 512 * scale - 1):
                    return
                w = max(int(width * (1 - 0.7 * step / steps)), 5)
                a, b = tuple(int(v) for v in point), tuple(int(v) for v in ahead)
                cv2.line(alpha, a, b, 255, w, cv2.LINE_AA)
                cv2.line(shade, a, b, int(min(tone + 60 * step / steps + 24 * depth, 255)), max(w - 3, 2), cv2.LINE_AA)
                point = ahead
                if depth < 3 and rng.random() < (0.9, 0.62, 0.3)[depth]:
                    turn = rng.choice([-1, 1]) * rng.uniform(0.5, 1.15)
                    curl(point.copy(), heading + turn, length * rng.uniform(0.28, 0.46), width * 0.62, tone, depth + 1)

        for _ in range(2):
            start = np.array([cell * scale / 2 + rng.normal(0, 60), 512 * scale - 2.0])
            curl(start, rng.normal(0, 0.18), 512 * scale * rng.uniform(0.80, 0.95), 24, 84, 0)
        x = column * cell
        sheet[:, x : x + cell, 0] = cv2.resize(shade, (cell, 512), interpolation=cv2.INTER_AREA)
        sheet[:, x : x + cell, 3] = cv2.resize(alpha, (cell, 512), interpolation=cv2.INTER_AREA)
    solid = sheet[..., 3] > 40
    spread = cv2.dilate(np.where(solid, sheet[..., 0], 0).astype(np.uint8), np.ones((9, 9)))
    sheet[..., 0] = np.where(solid, sheet[..., 0], spread)
    sheet[..., 1] = np.linspace(255, 0, 512).astype(np.uint8)[:, None]
    sheet[..., 2] = sheet[..., 0]
    target.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(target, "WEBP", quality=90, alpha_quality=95, method=6, exact=True)


def sphere_points(rng, count: int, low: float = -0.1) -> np.ndarray:
    y = rng.uniform(low, 1.0, count)
    angle = rng.uniform(0, 2 * np.pi, count)
    r = np.sqrt(np.maximum(1 - y * y, 0))
    return np.stack([np.cos(angle) * r, y, np.sin(angle) * r], 1)


def dome(mesh: Mesh, centre, radii, rng, rings: int = 5, sides: int = 9) -> None:
    """The dark heart of a bush, so that nobody looks through the leaves."""
    pos, tri = [], []
    wobble = rng.uniform(0.86, 1.1, (rings + 1, sides))
    for i in range(rings + 1):
        phi = np.pi / 2 * (i / rings)
        for j in range(sides):
            a = 2 * np.pi * j / sides
            n = np.array([np.cos(a) * np.cos(phi), np.sin(phi), np.sin(a) * np.cos(phi)])
            pos.append(centre + n * radii * (wobble[i, j] if i < rings else 1.0))
    for i in range(rings):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            tri += [(a, a + sides, b), (b, a + sides, b + sides)]
    pos = np.array(pos)
    nor = smooth_normals(pos, np.array(tri))
    height = np.clip((pos[:, 1] - pos[:, 1].min()) / np.ptp(pos[:, 1]), 0, 1)
    col = np.stack([0.18 + 0.4 * height, 0.15 * height, np.full(len(pos), rng.random()), np.zeros(len(pos))], 1)
    # The core samples the opaque strip at the root of the atlas.
    mesh.add(pos, nor, np.tile([-1.0, -1.0], (len(pos), 1)), col, tri)


def moss_bush(seed: int, lobes: int, spread: float, height: float, cards: int, width: float, reach: float) -> Mesh:
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    shapes = []
    for index in range(lobes):
        angle = 2 * np.pi * index / lobes + rng.normal(0, 0.4)
        distance = 0 if index == 0 else spread * rng.uniform(0.45, 1.0)
        size = rng.uniform(0.75, 1.1) * (1.15 if index == 0 else 0.8)
        centre = np.array([np.cos(angle) * distance, -0.05, np.sin(angle) * distance * 0.8])
        radii = np.array([0.42 * size, height * size, 0.40 * size]) * [spread * 1.15, 1, spread * 1.15]
        shapes.append((centre, radii))
        dome(mesh, centre, radii * 0.86, rng)
    each = max(cards // lobes, 1)
    for centre, radii in shapes:
        for direction in sphere_points(rng, each):
            normal = unit(direction / radii)
            foot = centre + direction * radii * 0.80
            if foot[1] < 0.02:
                foot[1] = 0.02
            # Skip cards that would start inside a neighbouring lobe.
            if any(np.sum(((foot - c) / (r * 0.8)) ** 2) < 0.8 for c, r in shapes if c is not centre):
                continue
            length = rng.uniform(0.75, 1.25) * reach
            out = unit(normal + UP * rng.uniform(0.0, 0.5) + rng.normal(0, 0.28, 3))
            droop = rng.uniform(0.15, 0.5) * length
            t = np.linspace(0, 1, 4)[:, None]
            path = foot + out * length * t - UP * droop * t**2
            across = unit(np.cross(out, rng.normal(0, 1, 3)))
            slot = rng.integers(0, 4)
            crown = np.clip(foot[1] / max(height, 0.1), 0, 1)
            shade = np.array([0.35, 0.6, 0.85, 1.0]) * (0.45 + 0.55 * crown)
            sway = np.array([0.1, 0.35, 0.7, 1.0]) * (0.3 + 0.7 * crown)
            colours = np.stack([shade, sway, np.full(4, rng.random()), np.zeros(4)], 1)
            soft = unit(normal * 0.8 + UP * 0.35)
            ribbon(mesh, path, np.full(4, width), across, soft, slot / 4 + 0.004, (slot + 1) / 4 - 0.004, colours)
    return mesh


def dead_shrub(seed: int, stems: int, height: float, lean: float) -> Mesh:
    rng = np.random.default_rng(seed)
    mesh = Mesh()

    def grow(start, heading, length, radius, depth):
        steps = 5 if depth < 2 else 3
        path, point = [start], start
        for _ in range(steps):
            heading = unit(heading + rng.normal(0, 0.24, 3) + UP * (0.10 if depth else 0.04))
            point = point + heading * length / steps
            path.append(point)
        radii = np.linspace(radius, radius * 0.45, steps + 1)
        sway = np.clip(np.array(path)[:, 1] / height, 0, 1) ** 1.5
        colour = np.stack([0.5 + 0.5 * sway, sway, np.full(steps + 1, rng.random()), np.zeros(steps + 1)], 1)
        tube(mesh, path, radii, 5 if depth == 0 else 3, colour, 3.0, cap=False)
        if depth < 3:
            for _ in range(rng.integers(2, 4) if depth < 2 else 2):
                at = rng.integers(max(steps // 2, 1), steps + 1)
                turn = unit(heading + rng.normal(0, 0.75, 3))
                grow(path[at], turn, length * rng.uniform(0.45, 0.72), radii[at] * 0.7, depth + 1)

    for index in range(stems):
        angle = 2 * np.pi * index / stems + rng.normal(0, 0.5)
        heading = unit(np.array([np.cos(angle) * lean, 1.0, np.sin(angle) * lean]))
        grow(np.array([np.cos(angle) * 0.05, -0.06, np.sin(angle) * 0.05]), heading, height * 0.55, 0.026, 0)
    return mesh


def grass_tuft(seed: int, blades: int, height: float, spread: float, width: float, segments: int = 3) -> Mesh:
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    for _ in range(blades):
        angle, tilt = rng.uniform(0, 2 * np.pi), rng.uniform(0.1, 0.65)
        out = np.array([np.cos(angle), 0, np.sin(angle)])
        foot = out * rng.uniform(0, spread) - UP * 0.03
        tall = height * rng.uniform(0.55, 1.1)
        t = np.linspace(0, 1, segments + 1)[:, None]
        path = foot + UP * tall * (t - 0.18 * t**2 * tilt) + out * tall * tilt * t**1.8
        across = np.array([-np.sin(angle), 0, np.cos(angle)])
        widths = width * np.array([1.0, 0.85, 0.55, 0.12])[: segments + 1] if segments == 3 else width * (1 - t[:, 0] * 0.9)
        s = t[:, 0]
        colours = np.stack([0.35 + 0.65 * s, s, np.full(len(s), rng.random()), np.zeros(len(s))], 1)
        ribbon(mesh, path, widths, across, unit(UP + out * 0.35), 0.0, 1.0, colours)
    return mesh


def crystal(seed: int, shards: int, height: float) -> Mesh:
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    for index in range(shards):
        size = height * (1.0 if index == 0 else rng.uniform(0.25, 0.7))
        angle = rng.uniform(0, 2 * np.pi)
        axis = unit(np.array([np.cos(angle), 0, np.sin(angle)]) * rng.uniform(0.05, 0.75) * (index > 0) + UP)
        side = unit(np.cross(axis, [0.3, 0.1, 1.0]))
        up = np.cross(side, axis)
        foot = np.array([np.cos(angle), 0, np.sin(angle)]) * 0.10 * height * (index > 0) - axis * 0.1 * size
        radius = size * rng.uniform(0.10, 0.16)
        turn = np.linspace(0, 2 * np.pi, 7)[:-1] + rng.uniform(0, 1)
        jitter = rng.uniform(0.8, 1.2, 6)
        ring = np.cos(turn)[:, None] * side + np.sin(turn)[:, None] * up
        low = foot + ring * (radius * 0.75 * jitter)[:, None]
        shoulder = rng.uniform(0.66, 0.86, 6)
        high = foot + ring * (radius * jitter)[:, None] + axis * (size * shoulder)[:, None]
        tip = foot + axis * size + side * radius * rng.uniform(-0.4, 0.4)
        for j in range(6):
            k = (j + 1) % 6
            for face in ((low[j], low[k], high[k], high[j]), (high[j], high[k], tip)):
                pos = np.array(face)
                normal = unit(np.cross(pos[1] - pos[0], pos[2] - pos[0]))
                if normal @ (ring[j] + ring[k]) < 0:
                    normal = -normal
                order = [(0, 2, 1), (0, 3, 2)] if len(pos) == 4 else [(0, 2, 1)]
                check = np.cross(pos[order[0][1]] - pos[0], pos[order[0][2]] - pos[0])
                if check @ normal < 0:
                    order = [(a, c, b) for a, b, c in order]
                along = np.clip((pos - foot) @ axis / size, 0, 1)
                colours = np.stack([0.3 + 0.7 * along, along, np.full(len(pos), rng.random()), along], 1)
                uv = np.stack([np.arange(len(pos)) % 2, along], 1)
                mesh.add(pos, np.tile(normal, (len(pos), 1)), uv, colours, order)
    return mesh


def bones(seed: int, ribs: int, size: float) -> Mesh:
    """What is left of something large: a curved spine half in the ash, with ribs standing out of it."""
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    t = np.linspace(0, 1, ribs + 4)
    spine = np.stack([(t - 0.5) * size * 2.2, 0.10 * size * np.sin(t * np.pi) + 0.02, 0.22 * size * np.sin(t * 2.4)], 1)
    grey = np.array([0.8, 0.0, 0.5, 0.0])
    tube(mesh, spine, 0.055 * size * (0.45 + np.sin(np.clip(t, 0.05, 0.95) * np.pi) * 0.6), 6, grey, 1.0)
    for i in range(1, len(t) - 1):
        # Vertebral spurs give the back its saw-edge.
        spur = np.array([spine[i], spine[i] + np.array([0.02, 0.17 * size * np.sin(t[i] * np.pi) + 0.03, 0])])
        tube(mesh, spur, [0.03 * size, 0.008 * size], 4, grey, 1.0)
    for i in range(2, ribs + 2):
        reach = size * (0.35 + 0.65 * np.sin(t[i] * np.pi))
        for side in (-1, 1):
            if rng.random() < 0.18:
                continue
            broken = rng.uniform(0.45, 1.0) if rng.random() < 0.45 else 1.0
            s = np.linspace(0, broken, 8)
            arc = np.stack(
                [
                    s * 0.16 * size + rng.normal(0, 0.01) * s,
                    0.62 * reach * np.sin(s * 2.45) + 0.02 * size,
                    side * 0.62 * reach * (1 - np.cos(s * 2.45)) * 0.72,
                ],
                1,
            )
            radii = 0.026 * size * (1 - 0.6 * s)
            shade = np.stack([0.55 + 0.45 * np.sin(s * 2.4), 0 * s, np.full(8, rng.random()), 0 * s], 1)
            tube(mesh, spine[i] + arc, radii, 5, shade, 1.0)
    return mesh


def main() -> None:
    root, work = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    sprig_atlas(root / "assets/models/scatter/moss_sprigs.webp")
    kit = {
        "moss_bush_a": moss_bush(11, 5, 0.85, 0.72, 250, 0.26, 0.44),
        "moss_bush_b": moss_bush(12, 7, 1.35, 0.85, 330, 0.28, 0.48),
        "moss_bush_c": moss_bush(13, 3, 0.55, 0.48, 150, 0.22, 0.37),
        "moss_bush_d": moss_bush(14, 6, 1.10, 1.25, 330, 0.30, 0.51),
        "moss_bush_a_far": moss_bush(11, 5, 0.85, 0.72, 60, 0.46, 0.48),
        "moss_bush_b_far": moss_bush(12, 7, 1.35, 0.85, 76, 0.50, 0.53),
        "moss_bush_c_far": moss_bush(13, 3, 0.55, 0.48, 36, 0.40, 0.41),
        "moss_bush_d_far": moss_bush(14, 6, 1.10, 1.25, 76, 0.52, 0.56),
        "dead_shrub_a": dead_shrub(21, 4, 1.3, 0.75),
        "dead_shrub_b": dead_shrub(22, 3, 1.9, 0.45),
        "dead_shrub_c": dead_shrub(23, 6, 0.8, 1.10),
        "ash_grass": grass_tuft(31, 26, 0.42, 0.16, 0.016),
        "crystal_a": crystal(41, 9, 1.0),
        "crystal_b": crystal(42, 5, 0.6),
        "bones_a": bones(51, 9, 1.4),
        "bones_b": bones(52, 6, 0.8),
    }
    for name, mesh in kit.items():
        write_glb(work / f"{name}.glb", mesh.arrays(), name)
        print(f"{name}: {mesh.triangles} triangles")


if __name__ == "__main__":
    main()
