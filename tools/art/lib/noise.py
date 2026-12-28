"""Deterministic 3D noise for sculpting and painting, vectorised in numpy."""

from __future__ import annotations

import numpy as np


def _hash(ix, iy, iz, seed):
    h = (ix.astype(np.uint32) * np.uint32(374761393) + iy.astype(np.uint32) * np.uint32(668265263)
         + iz.astype(np.uint32) * np.uint32(2147483647) + np.uint32(seed * 69069 + 1))
    h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
    h = (h ^ (h >> np.uint32(16))) * np.uint32(2246822519)
    return h ^ (h >> np.uint32(13))


def value(p, scale=1.0, seed=0):
    """Smooth value noise in -1..1; one feature is about `scale` metres wide."""
    with np.errstate(over="ignore"):
        q = np.asarray(p, np.float32) / scale
        cell = np.floor(q).astype(np.int32)
        f = q - cell
        f = f * f * f * (f * (f * 6 - 15) + 10)
        out = 0.0
        for dx in (0, 1):
            wx = f[..., 0] if dx else 1 - f[..., 0]
            for dy in (0, 1):
                wy = f[..., 1] if dy else 1 - f[..., 1]
                for dz in (0, 1):
                    wz = f[..., 2] if dz else 1 - f[..., 2]
                    h = _hash(cell[..., 0] + dx, cell[..., 1] + dy, cell[..., 2] + dz, seed)
                    out = out + wx * wy * wz * (h.astype(np.float32) / 2147483648.0 - 1.0)
    return out


def fbm(p, scale=1.0, octaves=4, gain=0.5, seed=0):
    total, amp, norm = 0.0, 1.0, 0.0
    for k in range(octaves):
        total = total + amp * value(p, scale / 2**k, seed + k * 17)
        norm += amp
        amp *= gain
    return total / norm


def ridged(p, scale=1.0, octaves=4, gain=0.5, seed=0):
    """0..1 with sharp crests: veins, cracks, wrinkles."""
    total, amp, norm = 0.0, 1.0, 0.0
    for k in range(octaves):
        total = total + amp * (1 - np.abs(value(p, scale / 2**k, seed + k * 31)))
        norm += amp
        amp *= gain
    return total / norm


def cells(p, scale=1.0, seed=0, jitter=0.9):
    """Worley noise: distance to the nearest and second-nearest point (in cells) and an id 0..1."""
    with np.errstate(over="ignore"):
        q = np.asarray(p, np.float32) / scale
        cell = np.floor(q).astype(np.int32)
        f = q - cell
        d1 = np.full(q.shape[:-1], 9.0, np.float32)
        d2, ident = d1.copy(), np.zeros_like(d1)
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    h = _hash(cell[..., 0] + dx, cell[..., 1] + dy, cell[..., 2] + dz, seed)
                    ox = (h & 1023) / 1023.0
                    oy = ((h >> 10) & 1023) / 1023.0
                    oz = ((h >> 20) & 1023) / 1023.0
                    d = ((dx + 0.5 + (ox - 0.5) * jitter - f[..., 0]) ** 2
                         + (dy + 0.5 + (oy - 0.5) * jitter - f[..., 1]) ** 2
                         + (dz + 0.5 + (oz - 0.5) * jitter - f[..., 2]) ** 2)
                    closer = d < d1
                    d2 = np.where(closer, d1, np.minimum(d2, d))
                    ident = np.where(closer, ox, ident)
                    d1 = np.where(closer, d, d1)
    return np.sqrt(d1), np.sqrt(d2), ident


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
