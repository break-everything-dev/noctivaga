#!/usr/bin/env python3
"""Draws what people left behind: the children's sun and Naani's slate in chapter 5, and the carving of
the cities that followed the sun in chapter 6.

Usage: draw_papers.py FONT.ttf OUT_DIR      (numpy, opencv, pillow)

FONT is Reenie Beanie (SIL Open Font License), see CREDITS.md.
"""
import pathlib
import sys

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

rng = np.random.default_rng(12)


def grain(h, w, scale, octaves=4):
    out, weight = np.zeros((h, w), np.float32), 0.0
    for i in range(octaves):
        s = max(int(scale / 2**i), 1)
        layer = rng.random((h // s + 2, w // s + 2)).astype(np.float32)
        out += cv2.resize(layer, (w, h), interpolation=cv2.INTER_CUBIC) * 0.5**i
        weight += 0.5**i
    return out / weight


def wax(mask, tooth, press=0.9):
    """Wax only takes on the high parts of the paper."""
    return np.clip((mask * press - tooth * 0.62) * 3.2, 0, 1) * np.clip(mask * 1.4, 0, 1)


def stroke(points, shape, width, jitter=2.0):
    points = np.asarray(points, np.float32)
    dense = []
    for a, b in zip(points, points[1:]):
        n = max(int(np.linalg.norm(b - a) / 6), 2)
        dense += [a + (b - a) * t for t in np.linspace(0, 1, n, endpoint=False)]
    dense = np.array([*dense, points[-1]])
    wander = cv2.GaussianBlur(rng.normal(0, 1, (len(dense), 2)).astype(np.float32), (1, 9), 2) * jitter * 2.4
    mask = np.zeros(shape, np.uint8)
    cv2.polylines(mask, [np.round((dense + wander) * 8).astype(np.int32)], False, 255, width, cv2.LINE_AA, 3)
    return cv2.GaussianBlur(mask, (0, 0), 1.2).astype(np.float32) / 255


def draw_sun(out):
    w, h = 1024, 768
    tooth = grain(h, w, 5, 3)
    paper = np.array([0.50, 0.55, 0.56]) * (0.82 + 0.25 * grain(h, w, 180)[..., None]) * (0.93 + 0.12 * tooth[..., None])
    layers = []
    yellow, red, black, blue = (0.12, 0.66, 0.93), (0.16, 0.26, 0.66), (0.10, 0.10, 0.12), (0.52, 0.40, 0.24)
    cx, cy, r = 505, 300, 128
    # Coloured in with zeal, round and round, not quite inside the line.
    for i in range(11):
        t = np.linspace(0, 2 * np.pi, 40) + rng.uniform(0, 6)
        rr = r * (0.1 + 0.092 * i)
        layers.append((stroke(np.stack([cx + np.cos(t) * rr, cy + np.sin(t) * rr * 0.97], 1), (h, w), 15, 3.5), yellow, 0.95))
    t = np.linspace(-0.2, 2 * np.pi + 0.1, 60)
    layers.append((stroke(np.stack([cx + np.cos(t) * r, cy + np.sin(t) * r], 1), (h, w), 10, 3), yellow, 1.1))
    for i in range(17):  # rays, long and short, and one that ran out of paper
        a = i / 17 * 2 * np.pi + rng.uniform(-0.06, 0.06)
        near, far = r + 24, r + (118 if i % 2 else 78) + rng.uniform(-14, 18)
        layers.append((stroke([(cx + np.cos(a) * near, cy + np.sin(a) * near), (cx + np.cos(a) * far, cy + np.sin(a) * far)], (h, w), 12, 2.5), yellow, 1.05))
    # The face.
    for dx in (-42, 45):
        t = np.linspace(0, 7, 16)
        layers.append((stroke(np.stack([cx + dx + np.cos(t) * 6, cy - 30 + np.sin(t) * 7], 1), (h, w), 9, 0.6), black, 1.3))
    t = np.linspace(0.35, np.pi - 0.3, 14)
    layers.append((stroke(np.stack([cx + 2 + np.cos(t) * 66, cy + 6 + np.sin(t) * 52], 1), (h, w), 9, 1.4), red, 1.3))
    # Everybody, under it, holding hands. One of them has very long hair.
    ground = 676
    for i in range(7):
        x, tall = 214 + i * 96 + rng.uniform(-8, 8), rng.uniform(86, 118) * (1.32 if i == 3 else 1.0)
        top = ground - tall
        t = np.linspace(0, 6.6, 18)
        ink = blue if i % 2 else black
        layers.append((stroke(np.stack([x + np.cos(t) * 15, top + np.sin(t) * 16], 1), (h, w), 7, 0.8), ink, 1.2))
        for path in ([(x, top + 16), (x, ground - 34)], [(x, ground - 34), (x - 15, ground)], [(x, ground - 34), (x + 17, ground - 2)], [(x - 48, top + 48), (x, top + 38), (x + 48, top + 50)]):
            layers.append((stroke(path, (h, w), 7, 1.2), ink, 1.2))
        if i == 3:
            for dx in (-15, 15):
                layers.append((stroke([(x + dx, top - 2), (x + dx * 1.5, top + 44)], (h, w), 8, 2), black, 1.2))
    layers.append((stroke([(120, ground + 10), (420, ground + 4), (900, ground + 12)], (h, w), 9, 3), black, 0.9))
    for mask, colour, press in layers:
        cover = wax(mask, tooth, press)[..., None]
        paper = paper * (1 - cover * 0.92) + np.array(colour) * cover * 0.92
    edge = np.minimum.reduce([*np.meshgrid(np.minimum(np.arange(w), w - 1 - np.arange(w)), np.minimum(np.arange(h), h - 1 - np.arange(h)))]).astype(np.float32)
    paper *= (0.72 + 0.28 * np.clip(edge / 60, 0, 1))[..., None]
    cv2.imwrite(str(out / "childrens_sun.webp"), np.clip(paper * 255, 0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 90])


def draw_slate(out, font_path):
    w, h = 1024, 768
    tooth = grain(h, w, 4, 3)
    slate = np.array([0.135, 0.125, 0.115]) * (0.8 + 0.4 * grain(h, w, 220)[..., None]) * (0.92 + 0.16 * tooth[..., None])
    # What was there before, wiped with a sleeve, many evenings over.
    ghost = np.zeros((h, w), np.float32)
    for row in range(5):
        y = 330 + row * 74
        x = 120
        while x < 690:
            long = rng.uniform(40, 120)
            ghost += stroke([(x, y + rng.uniform(-8, 8)), (x + long * 0.5, y + rng.uniform(-14, 14)), (x + long, y + rng.uniform(-8, 8))], (h, w), 7, 5)
            x += long + 26
    ghost = cv2.GaussianBlur(ghost, (0, 0), 7) * 0.16 + cv2.GaussianBlur(ghost, (0, 0), sigmaX=46, sigmaY=16) * 0.10
    slate += ghost[..., None] * np.array([0.62, 0.64, 0.66])

    def write(text, size, at, slant):
        image = Image.new("L", (w, h), 0)
        ImageDraw.Draw(image).text(at, text, 255, font=ImageFont.truetype(str(font_path), size), stroke_width=2)
        turned = cv2.warpAffine(np.array(image), cv2.getRotationMatrix2D(at, slant, 1.0), (w, h))
        return cv2.GaussianBlur(turned, (0, 0), 1.1).astype(np.float32) / 255

    chalk = np.array([0.80, 0.84, 0.86])
    for mask, press in (
        (write("Good news", 190, (108, 60), 1.6), 1.35),
        (stroke([(110, 262), (420, 250), (760, 246)], (h, w), 9, 2), 1.1),
        (write("look harder", 168, (190, 452), 2.4), 1.35),
    ):
        cover = wax(mask, tooth, press)[..., None]
        slate = slate * (1 - cover * 0.95) + chalk * cover * 0.95
    cv2.imwrite(str(out / "slate.webp"), np.clip(slate * 255, 0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 90])


def carve_cities(out):
    """Cut in stone: a long road, houses going along it, and a low sun that they are trying to keep."""
    w, h = 1024, 640
    cut = np.zeros((h, w), np.float32)

    def groove(points, width, jitter=1.0):
        nonlocal cut
        cut = np.maximum(cut, stroke(points, (h, w), width, jitter))

    ground = 452
    t = np.linspace(-0.05, np.pi + 0.05, 40)
    for r in (96, 78):
        groove(np.stack([846 + np.cos(t) * r, ground - np.sin(t) * r], 1), 9 if r == 96 else 4)
    for i in range(9):
        a = np.pi * (i + 0.5) / 9
        groove([(846 + np.cos(a) * 116, ground - np.sin(a) * 116), (846 + np.cos(a) * (168 if i % 2 else 146), ground - np.sin(a) * (168 if i % 2 else 146))], 6)
    groove([(30, ground + 4), (400, ground), (1000, ground - 2)], 9)
    groove([(30, ground + 44), (420, ground + 32), (1000, ground + 14)], 6)
    for i in range(24):  # sleepers of the road
        x = 44 + i * 41
        groove([(x, ground + 8), (x - 12, ground + 38 - i * 1.1)], 4, 0.6)
    for i in range(9):  # the city, house behind house, leaning a little into its way
        x, tall, wide = 92 + i * 66, rng.uniform(64, 128) * (1.25 if i in (3, 4) else 1.0), rng.uniform(42, 56)
        lean, top = 7, ground - tall - 16
        groove([(x, ground - 16), (x + lean, top), (x + wide / 2 + lean, top - 24), (x + wide + lean, top), (x + wide, ground - 16), (x, ground - 16)], 6)
        for k in range(2):
            c = (x + 11 + k * (wide - 22), ground - 6)
            s = np.linspace(0, 6.4, 14)
            groove(np.stack([c[0] + np.cos(s) * 9, c[1] + np.sin(s) * 9], 1), 4, 0.4)
        for k in range(int(tall // 34)):
            y = ground - 40 - k * 30
            groove([(x + 15, y), (x + 15, y - 11)], 5, 0.3)
            groove([(x + wide - 13, y), (x + wide - 13, y - 11)], 5, 0.3)
    for i in range(7):  # people walking beside it, not looking back
        x = 120 + i * 88 + rng.uniform(-14, 14)
        groove([(x, ground + 78), (x + 4, ground + 52)], 6, 0.4)
        groove([(x + 5, ground + 45), (x + 6, ground + 41)], 9, 0.2)
    worn = np.clip(grain(h, w, 150) * 1.7 - 0.38, 0, 1)
    depth = cv2.GaussianBlur(cut * worn, (0, 0), 1.6)
    height = -depth * 3.2 + (grain(h, w, 60) - 0.5) * 1.2 + (grain(h, w, 7) - 0.5) * 0.6
    dy, dx = np.gradient(height)
    normal = np.stack([-dx * 1.6, dy * 1.6, np.ones_like(dx)], -1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    cv2.imwrite(str(out / "cities_normal.webp"), np.clip((normal[..., ::-1] * 0.5 + 0.5) * 255, 0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 95])
    stone = np.array([0.275, 0.262, 0.25]) * (0.75 + 0.5 * grain(h, w, 120)[..., None]) * (0.9 + 0.2 * grain(h, w, 6)[..., None])
    stone = stone * (1 - 0.72 * depth[..., None])
    cv2.imwrite(str(out / "cities_albedo.webp"), np.clip(stone * 255, 0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 90])


if __name__ == "__main__":
    target = pathlib.Path(sys.argv[2])
    target.mkdir(parents=True, exist_ok=True)
    draw_sun(target)
    draw_slate(target, sys.argv[1])
    carve_cities(target)
