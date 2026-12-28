#!/usr/bin/env python3
"""Generate fire-hole crusts and other vents.

Usage: build_vents.py WORK_DIR

Vertex alpha is heat: 1 in the throat, less along the fissures, 0 on cold crust.
"""
import pathlib
import sys

import numpy as np

from meshkit import Mesh, smooth_normals, write_glb
from region.noise import Noise, smoothstep


def vent(seed: int, throat: float, lip: float, reach: float, fissures: int, rings: int = 26, sides: int = 72) -> Mesh:
    noise = Noise(seed)
    rng = np.random.default_rng(seed)
    angle = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    # Rings crowd around the lip, where the silhouette is.
    s = np.linspace(0, 1, rings)
    radius = np.where(s < 0.45, throat * 1.25 * (s / 0.45), throat * 1.25 + (reach - throat * 1.25) * ((s - 0.45) / 0.55) ** 1.5)
    r, a = np.meshgrid(radius, angle, indexing="ij")
    wobble = noise.fbm(np.cos(a) * 3 + 20, np.sin(a) * 3 + 20, 2.2, 3, salt=1) * 0.28
    x, z = np.cos(a) * r, np.sin(a) * r
    t = r / (throat * (1 + wobble))
    chunk = noise.fbm(x + 50, z + 50, 0.55, 4, "ridged", salt=2)
    height = lip * smoothstep(0.55, 1.05, t) * np.exp(-np.maximum(t - 1.05, 0) * throat * 1.15 / (reach * 0.33))
    height *= 1 + 0.45 * noise.fbm(np.cos(a) * 2 + 9, np.sin(a) * 2 + 9, 1.1, 3, salt=3)
    height += chunk * 0.09 * smoothstep(0.7, 1.1, t) * (1 - smoothstep(reach * 0.6, reach, r))
    heat = 1 - smoothstep(0.50, 0.98, t)
    for k in range(fissures):
        aim = 2 * np.pi * k / fissures + rng.normal(0, 0.25)
        length = rng.uniform(0.5, 1.0) * reach
        bent = aim + noise.fbm(r + 70 * k, r * 0 + 3, 0.8, 3, salt=10 + k) * 0.35
        off = np.abs(np.angle(np.exp(1j * (a - bent)))) * r
        cut = np.exp(-((off / (0.045 + 0.02 * k % 0.03)) ** 2)) * (1 - smoothstep(length * 0.5, length, r)) * smoothstep(0.6, 1.0, t)
        height -= cut * 0.10
        heat = np.maximum(heat, cut * 0.85 * (1 - smoothstep(throat, length, r) * 0.7))
    height -= smoothstep(reach * 0.7, reach, r) * 0.22
    height += 0.03
    pos = np.stack([x, height, z], -1).reshape(-1, 3)
    tri = []
    for i in range(rings - 1):
        for j in range(sides):
            p, q = i * sides + j, i * sides + (j + 1) % sides
            tri += [(p, q, p + sides), (q, q + sides, p + sides)]
    tri = np.array(tri)
    normals = smooth_normals(pos, tri)
    if normals[:, 1].mean() < 0:
        tri = tri[:, ::-1]
        normals = -normals
    occlusion = np.clip(0.35 + 0.65 * smoothstep(0.8, 1.3, t) + heat, 0, 1).reshape(-1)
    flat = heat.reshape(-1)
    colour = np.stack([occlusion, np.zeros_like(flat), np.zeros_like(flat), flat], 1)
    mesh = Mesh()
    mesh.add(pos, normals, pos[:, [0, 2]], colour, tri)
    return mesh


def main() -> None:
    work = pathlib.Path(sys.argv[1])
    for name, mesh in {
        "fire_hole_crust": vent(5, 0.62, 0.42, 2.6, 6),
        "vent_small": vent(8, 0.28, 0.20, 1.2, 4, 18, 40),
        "vent_great": vent(13, 5.5, 3.2, 17.0, 9, 34, 110),
    }.items():
        write_glb(work / f"{name}.glb", mesh.arrays(), name)
        print(f"{name}: {mesh.triangles} triangles")


if __name__ == "__main__":
    main()
