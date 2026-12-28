#!/usr/bin/env python3
"""Makes the white garment sewn with yellow flowers that Naani wears on the Last Road.

Usage: build_robe.py WORK_DIR TEXTURE_DIR      (numpy, opencv)
Then meshes_to_res.gd, as for the dead city. She lies along Z, feet towards -Z, on a bier 0.96 m wide.
"""
import pathlib
import sys

import cv2
import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "world"))
from meshkit import smooth_normals, write_glb  # noqa: E402

rng = np.random.default_rng(21)


def cloth(work: pathlib.Path) -> None:
    along, across = np.linspace(-1.02, 0.40, 96), np.linspace(-1, 1, 81)
    z, s = np.meshgrid(along, across, indexing="ij")
    ridge = np.interp(along, [-1.02, -0.88, -0.80, -0.55, -0.42, -0.25, -0.02, 0.12, 0.28, 0.40],
                      [0.02, 0.21, 0.20, 0.115, 0.145, 0.15, 0.19, 0.165, 0.215, 0.225])[:, None]
    wide = np.interp(along, [-1.02, -0.8, -0.42, -0.02, 0.15, 0.40], [0.12, 0.13, 0.17, 0.205, 0.17, 0.215])[:, None]
    # s runs over the cloth from edge to edge: over her, down her side, over the slab, down to the hem.
    reach = np.abs(s) * 0.86
    x = np.where(reach < 0.50, reach, 0.50 + 0.035 * np.sin((reach - 0.50) * 9))
    body = ridge * np.clip(1 - (np.minimum(reach, 0.5) / (wide * 1.55)) ** 2.4, 0, 1) ** 0.75
    legs = np.exp(-((np.minimum(reach, 0.5) / 0.05) ** 2)) * np.interp(along, [-0.9, -0.6, -0.25, 0.0], [0.02, 0.045, 0.035, 0.0])[:, None]
    hang = np.maximum(reach - 0.50, 0)
    y = 0.006 + body - legs - hang
    # Folds: long ones down her length, fuller where it falls.
    fold = np.sin(z * 7 + np.sin(s * 5) * 1.6) * 0.004 + np.sin(s * 31 + z * 3.5) * 0.004 * (1 - np.exp(-body * 40) * 0.6)
    y += np.where(hang > 0, 0, fold)
    x += np.where(hang > 0, 0.022 * np.sin(z * 26 + np.sign(s)) * np.clip(hang / 0.2, 0, 1), 0)
    pos = np.stack([x * np.sign(s), y, z], -1).reshape(-1, 3)
    n, m = z.shape
    ids = np.arange(n * m).reshape(n, m)
    a, b, c, d = ids[:-1, :-1].ravel(), ids[1:, :-1].ravel(), ids[1:, 1:].ravel(), ids[:-1, 1:].ravel()
    tri = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])
    normal = smooth_normals(pos, tri)
    if normal[ids[n // 2, m // 2], 1] < 0:
        tri, normal = tri[:, ::-1], -normal
    uv = np.stack([(s * 0.86 + 0.86) / 1.0, (z + 1.02) / 1.0], -1).reshape(-1, 2)
    shade = np.clip(0.55 + body * 2.2 + np.where(hang > 0, 0.1, 0.0), 0, 1).reshape(-1)
    colour = np.stack([shade, shade, shade, np.ones_like(shade)], 1)
    write_glb(work / "robe.glb", {"pos": pos, "nor": normal, "uv": uv, "col": colour, "tri": tri}, "robe")


def stitch(canvas, points, colour, width):
    """Thread: short, slightly raised stitches with a dark gap between them."""
    points = np.asarray(points, float)
    way = np.linalg.norm(np.diff(points, axis=0), axis=1)
    length = np.concatenate([[0], np.cumsum(way)])
    step = 13.0
    for at in np.arange(0, length[-1], step):
        p = [np.array([np.interp(t, length, points[:, k]) for k in (0, 1)]) + rng.normal(0, 0.7, 2) for t in (at, min(at + step * 0.8, length[-1]))]
        a, b = (tuple(np.round(q * 8).astype(int)) for q in p)
        tone = np.array(colour) * rng.uniform(0.82, 1.1)
        cv2.line(canvas, (a[0] + 12, a[1] + 16), (b[0] + 12, b[1] + 16), (0.40, 0.42, 0.43), width, cv2.LINE_AA, 3)
        cv2.line(canvas, a, b, tuple(np.clip(tone, 0, 1).tolist()), width, cv2.LINE_AA, 3)


def embroidery(folder: pathlib.Path) -> None:
    size = 1536
    y, x = np.mgrid[0:size, 0:size]
    weave = 0.5 + 0.25 * np.sin(x * np.pi / 2.0) * (y // 2 % 2) + 0.25 * np.sin(y * np.pi / 2.0) * (x // 2 % 2)
    drift = cv2.resize(rng.random((9, 9)).astype(np.float32), (size, size), interpolation=cv2.INTER_CUBIC)
    canvas = (np.array([0.80, 0.86, 0.88])[None, None] * (0.90 + 0.07 * weave + 0.06 * drift)[..., None]).astype(np.float32)
    yellow, heart, stem = (0.16, 0.66, 0.90), (0.10, 0.36, 0.62), (0.34, 0.50, 0.44)
    spots = []
    while len(spots) < 30:
        p = rng.uniform(90, size - 90, 2)
        if all(np.hypot(*(p - q)) > 205 for q in spots):
            spots.append(p)
    for p in spots:
        big, turn, petals = rng.uniform(34, 56), rng.uniform(0, 6.28), rng.integers(5, 7)
        bend = rng.uniform(-1.2, 1.2)
        t = np.linspace(0, 1, 18)[:, None]
        foot = p + np.array([np.sin(turn) * 40, big * 2.6])
        stitch(canvas, p * (1 - t) + foot * t + np.stack([np.sin(t[:, 0] * 3.1) * 22 * bend, t[:, 0] * 0], 1), stem, 5)
        for side in (-1, 1):
            q = p * 0.45 + foot * 0.55
            stitch(canvas, [q, q + [side * 24, -14], q + [side * 40, -10]], stem, 5)
        for k in range(petals):
            a = turn + k * 2 * np.pi / petals
            for spread in (-0.26, -0.13, 0.0, 0.13, 0.26):  # each petal is a fan of satin stitches
                far = big * (1.0 - abs(spread) * 1.1)
                stitch(canvas, [p + 9 * np.array([np.cos(a + spread), np.sin(a + spread)]), p + far * np.array([np.cos(a + spread), np.sin(a + spread)])], yellow, 7)
        for k in range(7):
            a = k * 0.9
            stitch(canvas, [p + 5 * np.array([np.cos(a), np.sin(a)]), p + 9 * np.array([np.cos(a + 1), np.sin(a + 1)])], heart, 6)
    cv2.imwrite(str(folder / "yellow_flowers.webp"), np.clip(canvas * 255, 0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 90])


if __name__ == "__main__":
    out = pathlib.Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    cloth(pathlib.Path(sys.argv[1]))
    embroidery(out)
