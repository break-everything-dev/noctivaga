#!/usr/bin/env python3
"""Pack the terrain layers into two texture-array strips, plus shared detail maps.

Usage: build_textures.py CACHE_DIR REPO_ROOT

Output, in assets/textures/terrain (slices stacked top to bottom, order in LAYERS):
  layers_albedo.webp   rgb = neutralised albedo, a = height (for height blending)
  layers_normal.webp   rg = normal, b = roughness, a = ambient occlusion

Every layer is pulled towards one charcoal palette here, not in the shader, so
that rocks, ground and monuments agree without per-material fiddling.
"""
import pathlib
import sys

import cv2
import numpy as np
from PIL import Image

SIZE = 1024
# source, mean sRGB value wanted, tint, how much of the source colour survives, contrast
LAYERS = [
    ("ash", "snow_floor", 0.40, (1.00, 0.985, 0.97), 0.0, 0.85),
    ("sand", "sand_03", 0.33, (1.00, 0.97, 0.95), 0.0, 1.6),
    ("rock", "rock_face_03", 0.235, (0.97, 0.99, 1.03), 0.06, 1.3),
    ("scree", "rocky_gravel", 0.26, (1.00, 0.98, 0.97), 0.10, 1.05),
    ("moss", "mossy_rock", 0.25, (0.96, 1.00, 0.90), 0.12, 1.0),
    ("cracked", "mud_cracked_dry_03", 0.27, (1.02, 0.98, 0.95), 0.10, 1.2),
]


def load(path: pathlib.Path, gray: bool = False) -> np.ndarray:
    flag = cv2.IMREAD_ANYDEPTH | (cv2.IMREAD_GRAYSCALE if gray else cv2.IMREAD_COLOR)
    image = cv2.imread(str(path), flag)
    if image is None:
        raise SystemExit(f"missing source {path}")
    image = image.astype(np.float32) / (65535.0 if image.dtype == np.uint16 else 255.0)
    if not gray:
        image = image[..., ::-1]
    if image.shape[0] != SIZE:
        image = cv2.resize(image, (SIZE, SIZE), interpolation=cv2.INTER_AREA)
    return image


def flatten(gray: np.ndarray, sigma: float = 170.0) -> np.ndarray:
    """Remove the slow brightness drift that makes a tile visible from afar."""
    tiled = np.tile(gray, (3, 3))
    small = cv2.resize(tiled, None, fx=0.125, fy=0.125, interpolation=cv2.INTER_AREA)
    low = cv2.GaussianBlur(small, (0, 0), sigma / 8.0)
    low = cv2.resize(low, (SIZE * 3, SIZE * 3), interpolation=cv2.INTER_CUBIC)
    low = low[SIZE : SIZE * 2, SIZE : SIZE * 2]
    return gray - 0.8 * (low - low.mean())


def normalise(gray: np.ndarray) -> np.ndarray:
    lo, hi = np.percentile(gray, (1.0, 99.0))
    return np.clip((gray - lo) / max(hi - lo, 1e-4), 0.0, 1.0)


def build_layer(cache: pathlib.Path, spec: tuple) -> tuple[np.ndarray, np.ndarray]:
    _, source, mean, tint, keep, contrast = spec
    folder = cache / "textures" / source
    colour = load(folder / "diff.png")
    luma = colour @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    base = flatten(luma)
    base = (base - base.mean()) * contrast * (mean / max(luma.mean(), 1e-3)) + mean
    chroma = colour / np.maximum(luma[..., None], 0.02)
    chroma = 1.0 + (np.clip(chroma, 0.4, 1.8) - 1.0) * keep
    albedo = np.clip(base[..., None] * chroma * np.array(tint, np.float32), 0.02, 0.95)
    height = normalise(load(folder / "disp.png", gray=True))
    normal = load(folder / "nor.png")
    rough = load(folder / "rough.png", gray=True)
    ao = load(folder / "ao.png", gray=True)
    first = np.dstack([albedo, height])
    second = np.dstack([normal[..., 0], normal[..., 1], rough, ao])
    return first, second


def save(slices: list[np.ndarray], target: pathlib.Path, **options) -> None:
    strip = (np.concatenate(slices, axis=0) * 255.0 + 0.5).astype(np.uint8)
    target.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(strip, "RGBA").save(target, "WEBP", method=6, exact=True, **options)
    print(target.name, strip.shape, f"{target.stat().st_size / 1e6:.2f} MB")


def main() -> None:
    cache, root = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    pairs = [build_layer(cache, spec) for spec in LAYERS]
    out = root / "assets/textures/terrain"
    save([p[0] for p in pairs], out / "layers_albedo.webp", quality=88, alpha_quality=90)
    save([p[1] for p in pairs], out / "layers_normal.webp", quality=93, alpha_quality=88)


if __name__ == "__main__":
    main()
