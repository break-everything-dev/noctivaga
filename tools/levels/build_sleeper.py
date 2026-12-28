#!/usr/bin/env python3
"""Generate the thing asleep in the Lesser Redoubt: a hill of hide, folded on itself, no face to be seen.

Usage: build_sleeper.py WORK_DIR      (python3 with numpy and scipy)
Then meshes_to_res.gd, as for the dead city. Vertex colour: r occlusion, g how far the breath lifts it.
"""
import pathlib
import sys

import numpy as np
from scipy.ndimage import gaussian_filter

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "world"))
from meshkit import smooth_normals, surface_nets, write_glb  # noqa: E402

STEP = 0.28
LOW, HIGH = np.array([-16.0, -1.2, -11.0]), np.array([16.5, 11.0, 11.5])


def smooth_min(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def main() -> None:
    axes = [np.arange(LOW[i], HIGH[i], STEP) for i in range(3)]
    x, y, z = np.meshgrid(*axes, indexing="ij")

    def ellipsoid(cx, cy, cz, rx, ry, rz):
        d = np.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + ((z - cz) / rz) ** 2)
        return (d - 1) * min(rx, ry, rz)

    def limb(points, radii):
        field = np.full(x.shape, 1e3)
        points = np.asarray(points, float)
        for a, b, ra, rb in zip(points, points[1:], radii, radii[1:]):
            ab = b - a
            t = np.clip(((x - a[0]) * ab[0] + (y - a[1]) * ab[1] + (z - a[2]) * ab[2]) / (ab @ ab), 0, 1)
            d = np.sqrt((x - a[0] - ab[0] * t) ** 2 + (y - a[1] - ab[1] * t) ** 2 + (z - a[2] - ab[2] * t) ** 2)
            field = smooth_min(field, d - (ra + (rb - ra) * t), 0.6)
        return field

    body = ellipsoid(-1, 2.6, 0, 11.5, 6.2, 6.4)
    body = smooth_min(body, ellipsoid(6.5, 3.6, -0.5, 6.0, 5.4, 5.6), 2.2)  # shoulders
    body = smooth_min(body, ellipsoid(-8.5, 2.2, 1.2, 5.0, 4.8, 5.4), 1.6)  # haunch
    body = smooth_min(body, limb([(9, 5, 2), (13, 3.6, 5.4), (11, 1.6, 8.6), (4.5, 0.9, 9.0)], [2.6, 2.2, 1.7, 1.1]), 1.0)  # an arm over what may be its head
    body = smooth_min(body, limb([(-11, 2.0, 3), (-13.4, 1.4, 6.4), (-8, 0.8, 8.6), (-2, 0.6, 9.4)], [2.0, 1.5, 1.0, 0.5]), 0.8)
    body = smooth_min(body, ellipsoid(12.2, 1.6, 1.0, 3.4, 2.8, 3.6), 0.8)
    for i in range(15):  # the spine
        t = i / 14
        cx, cz = -11.5 + t * 21, -0.4 + np.sin(t * 5) * 0.5
        cy = 6.4 + 2.3 * np.sin(t * 2.9) - (0.9 if t < 0.15 else 0)
        body = smooth_min(body, ellipsoid(cx, cy, cz, 0.55, 0.95, 0.62), 0.55)
    # Folds run round the body, deeper where it bends; fine wrinkles across them.
    noise = gaussian_filter(np.random.default_rng(3).standard_normal(x.shape), 5)
    noise /= np.abs(noise).max()
    folds = np.sin((x * 1.9 + np.abs(z) * 0.55 + noise * 5.0)) * 0.5 + 0.5
    body += (folds**3) * 0.34 * np.clip(1.4 - np.abs(x + 1) / 14, 0.3, 1)
    body += noise * 0.35
    pos, tri = surface_nets(body, LOW, STEP)
    normal = smooth_normals(pos, tri)
    keep = pos[tri][:, :, 1].max(1) > -0.6
    tri = tri[keep]
    lift = np.clip((pos[:, 1] - 0.4) / 5.0, 0, 1) * np.clip(1.25 - np.abs(pos[:, 0] + 1) / 13, 0, 1) * np.clip(1.5 - np.abs(pos[:, 2]) / 8, 0, 1)
    hollow = np.interp(pos[:, 1], [-1, 1.2, 4], [0.35, 0.8, 1.0])
    creases = 1 - 0.55 * (np.sin(pos[:, 0] * 1.9 + np.abs(pos[:, 2]) * 0.55) * 0.5 + 0.5) ** 4
    colour = np.stack([hollow * creases, lift, np.random.default_rng(1).uniform(0.4, 0.6, len(pos)), np.ones(len(pos))], 1)
    arrays = {"pos": pos, "nor": normal, "uv": pos[:, [0, 2]], "col": colour, "tri": tri}
    write_glb(pathlib.Path(sys.argv[1]) / "sleeper.glb", arrays, "sleeper")
    print(len(tri), "triangles, size", np.ptp(pos, 0).round(1))


if __name__ == "__main__":
    main()
