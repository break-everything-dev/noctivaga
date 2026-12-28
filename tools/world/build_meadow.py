#!/usr/bin/env python3
"""Generate what grows in the prologue meadow: grass, wildflowers, hedges and elms.

Usage: build_meadow.py REPO_ROOT WORK_DIR

Vertex colour: r occlusion, g sway (0 root to 1 tip), b random per blade or leaf,
a part: 0 leaf or blade, 0.5 petal, 1 wood. Leaf cards use assets/models/meadow/leaves.webp:
two clusters of elm and two of hawthorn, r shade, g red-ness of the leaf edge, a coverage.
"""
import pathlib
import sys

import cv2
import numpy as np
from PIL import Image

from build_plants import sphere_points
from meshkit import Mesh, ribbon, tube, unit, write_glb

UP = np.array([0.0, 1.0, 0.0])


def leaves(target: pathlib.Path) -> None:
    rng = np.random.default_rng(3)
    cell, scale = 256, 4
    sheet = np.zeros((256, cell * 4, 4), np.uint8)
    for column in range(4):
        big = cell * scale
        shade, edge, alpha = (np.zeros((big, big), np.uint8) for _ in range(3))
        elm = column < 2
        stems = []
        for _ in range(4 if elm else 6):
            heading, point = rng.normal(0, 0.55), np.array([big / 2 + rng.normal(0, 60), big * 0.97])
            for _ in range(11):
                heading += rng.normal(0, 0.16)
                ahead = point + np.array([np.sin(heading), -np.cos(heading)]) * big * 0.078
                cv2.line(alpha, tuple(point.astype(int)), tuple(ahead.astype(int)), 255, 9, cv2.LINE_AA)
                cv2.line(shade, tuple(point.astype(int)), tuple(ahead.astype(int)), 60, 9, cv2.LINE_AA)
                stems.append((ahead, heading))
                point = ahead
        rng.shuffle(stems)
        for at, heading in stems:
            for side in (-1, 1, 1 if rng.random() < 0.5 else -1):
                aim = heading + side * rng.uniform(0.5, 1.25)
                size = rng.uniform(60, 104) if elm else rng.uniform(44, 74)
                middle = at + np.array([np.sin(aim), -np.cos(aim)]) * size * 0.75
                if not (size < middle[0] < big - size and size < middle[1] < big - 8):
                    continue
                tone = int(rng.uniform(105, 235))
                box = (tuple(middle.tolist()), (size * (0.98 if elm else 1.0), size * 1.75 if elm else size * 1.4), np.degrees(aim))
                cv2.ellipse(alpha, box, 255, -1, cv2.LINE_AA)
                cv2.ellipse(shade, box, tone, -1, cv2.LINE_AA)
                cv2.ellipse(edge, box, int(rng.uniform(0, 255)), -1, cv2.LINE_AA)
                rib = np.array([np.sin(aim), -np.cos(aim)]) * size * 0.8
                cv2.line(shade, tuple((middle - rib).astype(int)), tuple((middle + rib).astype(int)), int(tone * 0.72), 5, cv2.LINE_AA)
        x = column * cell
        for channel, layer in ((0, shade), (1, edge), (3, alpha)):
            sheet[:, x : x + cell, channel] = cv2.resize(layer, (cell, 256), interpolation=cv2.INTER_AREA)
    solid = sheet[..., 3] > 40
    for channel in (0, 1):
        spread = cv2.dilate(np.where(solid, sheet[..., channel], 0).astype(np.uint8), np.ones((9, 9)))
        sheet[..., channel] = np.where(solid, sheet[..., channel], spread)
    target.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(target, "WEBP", quality=90, alpha_quality=95, method=6, exact=True)


def clump(seed: int, blades: int, height: float, spread: float, width: float, segments: int, seeds: int) -> Mesh:
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    s = np.linspace(0, 1, segments + 1)
    for index in range(blades):
        angle, around, lean = rng.uniform(0, 2 * np.pi), rng.uniform(0, 2 * np.pi), rng.uniform(0.05, 0.42)
        out = np.array([np.cos(angle), 0, np.sin(angle)])
        foot = np.array([np.cos(around), 0, np.sin(around)]) * spread * np.sqrt(rng.random())
        eared = index < seeds
        tall = height * (rng.uniform(1.05, 1.35) if eared else rng.uniform(0.55, 1.0))
        path = foot + UP * (tall * (s - 0.16 * lean * s**2))[:, None] + out * (tall * lean * s**2)[:, None]
        profile = (1 - 0.9 * s**1.6) if not eared else np.where(s > 0.7, 1.15, 0.28)
        widths = width * profile
        if eared:
            widths[-1] = width * 0.2
        colours = np.stack([0.30 + 0.70 * s, s, np.full(len(s), rng.random()), np.full(len(s), 0.25 if eared else 0.0)], 1)
        ribbon(mesh, path, widths, np.array([-np.sin(angle), 0, np.cos(angle)]), unit(UP * 0.9 + out * 0.5), 0, 1, colours)
    return mesh


def flower(seed: int, stems: int, height: float, petals: int, reach: float, cup: float) -> Mesh:
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    for _ in range(stems):
        angle = rng.uniform(0, 2 * np.pi)
        foot = np.array([np.cos(angle), 0, np.sin(angle)]) * rng.uniform(0, 0.16)
        lean = np.array([rng.normal(0, 0.12), 0, rng.normal(0, 0.12)])
        tall, pick = height * rng.uniform(0.7, 1.15), rng.random()
        s = np.linspace(0, 1, 4)
        path = foot + UP * (tall * s)[:, None] + lean * (tall * s**2)[:, None]
        colours = np.stack([0.3 + 0.6 * s, s, np.full(4, pick), np.zeros(4)], 1)
        ribbon(mesh, path, np.full(4, 0.010), np.array([1.0, 0, 0]), unit(UP + lean), 0, 1, colours)
        head, face = path[-1], unit(UP + lean * 3 + rng.normal(0, 0.18, 3))
        side = unit(np.cross(face, [0.3, 0.2, 1.0]))
        up = np.cross(side, face)
        for k in range(petals):
            a = 2 * np.pi * k / petals
            ray, across = np.cos(a) * side + np.sin(a) * up, -np.sin(a) * side + np.cos(a) * up
            wide = reach * np.pi / petals * 0.92
            tip = head + ray * reach + face * reach * cup
            mid = head + ray * reach * 0.5 + face * reach * cup * 0.35
            points = [head, mid - across * wide * 0.8, tip, mid + across * wide * 0.8]
            colour = [[0.55, 1, pick, 0.5], [0.9, 1, pick, 0.5], [1, 1, pick, 0.5], [0.9, 1, pick, 0.5]]
            mesh.add(points, np.tile(unit(face * 1.0 + ray * 0.2), (4, 1)), [[0, 0], [0.5, 0], [1, 0], [0.5, 0]], colour, [(0, 2, 1), (0, 3, 2)])
        eye = [head + face * reach * 0.12]
        eye += [head + (np.cos(a) * side + np.sin(a) * up) * reach * 0.24 for a in np.linspace(0, 2 * np.pi, 7)[:-1]]
        mesh.add(eye, np.tile(face, (7, 1)), np.full((7, 2), 2.0), np.tile([1, 1, pick, 0.75], (7, 1)), [(0, 1 + (j + 1) % 6, 1 + j) for j in range(6)])
    return mesh


def foliage(mesh: Mesh, rng, centre, radii, cards: int, size: float, column: int, low: float = -0.35) -> None:
    for direction in sphere_points(rng, cards, low):
        normal = unit(direction / radii)
        at = centre + direction * radii * rng.uniform(0.72, 1.0)
        out = unit(normal + rng.normal(0, 0.5, 3))
        across = unit(np.cross(out, rng.normal(0, 1, 3)))
        length = size * rng.uniform(0.8, 1.25)
        path = np.stack([at - out * length * 0.35, at + out * length * 0.65 - UP * length * 0.12])
        slot = column + rng.integers(0, 2)
        depth = np.clip((direction[1] + 0.4) / 1.4, 0, 1)
        shade = 0.40 + 0.60 * depth
        colours = np.array([[shade * 0.8, 0.5, rng.random(), 0.0], [shade, 1.0, rng.random(), 0.0]])
        colours[1, 2] = colours[0, 2]
        ribbon(mesh, path, np.full(2, length * 0.95), across, unit(normal + UP * 0.25), slot / 4 + 0.004, (slot + 1) / 4 - 0.004, colours)


def hedge(seed: int) -> Mesh:
    """Four metres of hawthorn, a little taller than a man can see over."""
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    for index in range(5):
        x = (index - 2) * 0.95 + rng.normal(0, 0.1)
        radii = np.array([0.85, rng.uniform(0.85, 1.12), 0.62])
        centre = np.array([x, 0.80 + rng.normal(0, 0.05), rng.normal(0, 0.08)])
        for k in range(3):
            foot = np.array([x + rng.normal(0, 0.2), -0.1, rng.normal(0, 0.12)])
            tube(mesh, [foot, foot + [rng.normal(0, 0.1), 0.45, rng.normal(0, 0.1)], centre + rng.normal(0, 0.25, 3)], [0.05, 0.04, 0.015], 4, [0.4, 0.0, rng.random(), 1.0], cap=False)
        foliage(mesh, rng, centre, radii, 125, 0.46, 2, -0.85)
    return mesh


def elm(seed: int, height: float, cards: int, leaf: float) -> Mesh:
    """An English elm: a tall trunk, a narrow waist, and a crown like piled cloud."""
    rng = np.random.default_rng(seed)
    mesh = Mesh()
    trunk = [np.array([0, -0.4, 0.0])]
    drift = rng.normal(0, 0.05, 2)
    for k in range(1, 8):
        trunk.append(np.array([drift[0] * k * 2 + rng.normal(0, 0.15), height * 0.11 * k, drift[1] * k * 2 + rng.normal(0, 0.15)]))
    trunk = np.array(trunk)
    radii = np.linspace(0.62, 0.12, 8) * height / 22
    radii[0] *= 1.7
    wood = np.stack([np.linspace(0.45, 0.9, 8), np.linspace(0, 0.35, 8), np.full(8, 0.5), np.ones(8)], 1)
    tube(mesh, trunk, radii, 9, wood, 0.4, cap=False)
    lobes = []
    for k in range(11):
        level = 0.34 + 0.62 * (k / 10) ** 0.9
        angle = k * 2.4 + rng.normal(0, 0.3)
        # Two storeys with a waist between them: the elm's own outline.
        girth = height * (0.21 * np.sin(np.clip((level - 0.26) / 0.74, 0, 1) * np.pi) ** 0.7 + 0.035)
        centre = np.array([np.cos(angle) * girth * 0.78, height * level, np.sin(angle) * girth * 0.78])
        size = height * rng.uniform(0.115, 0.165)
        lobes.append((centre, np.array([size, size * 0.82, size])))
        base = trunk[min(int(level * 7), 7)]
        middle = (base + centre) / 2 + [0, height * 0.03, 0]
        tube(mesh, [base, middle, centre], [radii[4] * 0.6, radii[4] * 0.42, radii[4] * 0.14], 5, [[0.5, 0.2, 0.5, 1], [0.6, 0.3, 0.5, 1], [0.7, 0.5, 0.5, 1]], 0.4, cap=False)
        for _ in range(3):
            tip = centre + unit(rng.normal(0, 1, 3) + [0, 0.4, 0]) * size * 0.95
            tube(mesh, [middle, (middle + tip) / 2 + rng.normal(0, 0.3, 3), tip], [radii[4] * 0.3, radii[4] * 0.2, 0.02], 3, [0.7, 0.6, 0.5, 1], 0.4, cap=False)
    lobes.append((np.array([0, height * 0.95, 0]), np.array([1.0, 0.8, 1.0]) * height * 0.12))
    for centre, size in lobes:
        foliage(mesh, rng, centre, size, cards // len(lobes), leaf, 0, -0.55)
    return mesh


def main() -> None:
    root, work = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    leaves(root / "assets/models/meadow/leaves.webp")
    kit = {
        "grass_near": clump(1, 13, 0.62, 0.24, 0.015, 3, 3),
        "grass_mid": clump(2, 8, 0.64, 0.38, 0.030, 2, 2),
        "grass_far": clump(3, 6, 0.62, 0.62, 0.085, 1, 0),
        "flower_daisy": flower(4, 4, 0.52, 9, 0.040, 0.12),
        "flower_cup": flower(5, 5, 0.46, 5, 0.026, 0.75),
        "flower_bell": flower(6, 3, 0.60, 6, 0.032, 1.2),
        "hedge_a": hedge(7),
        "hedge_b": hedge(8),
        "elm_a": elm(9, 24.0, 1500, 2.1),
        "elm_b": elm(10, 20.0, 1250, 2.0),
        "elm_a_far": elm(9, 24.0, 330, 4.1),
        "elm_b_far": elm(10, 20.0, 280, 3.8),
    }
    for name, mesh in kit.items():
        write_glb(work / f"{name}.glb", mesh.arrays(), name)
        print(f"{name}: {mesh.triangles} triangles")


if __name__ == "__main__":
    main()
