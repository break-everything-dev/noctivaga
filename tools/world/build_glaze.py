"""Draws the glazed rock round the Gas Fountain of chapter 4, as pictures for a decal.

    python tools/world/build_glaze.py

Writes assets/textures/glaze/{albedo,orm,emission}.webp: a disc of dark glass with a curled rim,
crazed like a pot, whose cracks glow the more the nearer they are to the middle.
"""

from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

SIZE = 1024
#: Metres across, and the radius of the glaze. Must agree with the decal and with Scorch.reach.
ACROSS, RADIUS = 70.0, 33.0
OUT = Path(__file__).resolve().parents[2] / "assets/textures/glaze"


def noise(chance, blur):
    field = gaussian_filter(chance.standard_normal((SIZE, SIZE)), blur * SIZE / 2048, mode="wrap")
    return field / np.abs(field).max()


def cells(chance, per_metre, points):
    """Distance to the nearest crack between random plates, in metres."""
    seeds = chance.uniform(-ACROSS / 2, ACROSS / 2, (int((ACROSS * per_metre) ** 2), 2))
    near, _ = cKDTree(seeds).query(points, k=2)
    return ((near[:, 1] - near[:, 0]) / 2).reshape(SIZE, SIZE)


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def main():
    chance = np.random.default_rng(4)
    line = (np.arange(SIZE) + 0.5) / SIZE * ACROSS - ACROSS / 2
    x, y = np.meshgrid(line, line)
    warp = noise(chance, 24)
    points = np.stack([x + 0.5 * warp, y + 0.5 * noise(chance, 24)], -1).reshape(-1, 2)
    big, small = cells(chance, 0.42, points), cells(chance, 1.5, points)
    away = np.hypot(x, y)
    ragged = away + 0.35 * noise(chance, 10)
    inside = 1 - smooth(RADIUS - 0.35, RADIUS + 0.05, ragged)
    rim = np.exp(-(((ragged - RADIUS + 0.7) / 0.5) ** 2))
    near = np.clip(1 - away / RADIUS, 0, 1)
    crack = np.maximum(1 - smooth(0.02, 0.085, big), 0.45 * (1 - smooth(0.01, 0.045, small)))
    flow = 0.5 + 0.5 * noise(chance, 60)

    glass = np.array([0.050, 0.056, 0.070]) * (0.7 + 0.6 * flow[..., None])
    albedo = glass + rim[..., None] * np.array([0.16, 0.15, 0.14])
    alpha = inside * (0.62 + 0.38 * np.maximum(rim, crack))
    rough = 0.10 + 0.16 * flow + 0.5 * crack
    heat = inside * (crack * (0.30 + 0.9 * near) + 0.55 * rim + 0.10 * near * flow)
    fire = np.stack([heat, heat**1.7 * 0.36, heat**3 * 0.07], -1)

    OUT.mkdir(parents=True, exist_ok=True)
    encoded = np.clip(albedo, 0, 1) ** (1 / 2.2)
    save("albedo", np.dstack([encoded, alpha]))
    save("orm", np.dstack([1 - 0.5 * crack, rough, np.zeros_like(rough), alpha]))
    save("emission", np.dstack([np.clip(fire, 0, 1) ** (1 / 2.2), alpha]))


def save(name, picture):
    data = (np.clip(picture, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(data).save(OUT / f"{name}.webp", quality=86, method=4)


if __name__ == "__main__":
    main()
