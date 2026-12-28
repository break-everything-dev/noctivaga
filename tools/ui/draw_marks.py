#!/usr/bin/env python3
"""Draws the wordmark, the sign of the Word and the application icon.

    python3 tools/ui/draw_marks.py            writes assets/ui/*.svg, *.png and icon.ico

The letters are drawn here, stroke by stroke, as a chisel would leave them: straight cuts that
narrow at the waist and flare at both ends. The I stands in the exact middle of the word, and the
light in the Tower stands above it. PNG files are made with rsvg-convert (librsvg).
"""

import math
import struct
import subprocess
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "assets" / "ui"

BONE = "#dde0da"
STEEL = "#7d8a8f"
EMBER = "#ff9a3d"
EMBER_CORE = "#ffe3b0"

CAP = 700.0
THICK = 88.0
THIN = 42.0
FLARE = 15.0
DIP = 7.0  # how far a terminal is hollowed


# --- Letters. Each returns (path data, advance); y runs down, the cap line is 0. ---


def cut(top_left, top_right, bottom_right, bottom_left, waist, top_dip=DIP, bottom_dip=DIP):
    """One chisel cut: four corners, sides drawn in by `waist`, hollow terminals."""

    def middle(a, b):
        return ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)

    right = middle(top_right, bottom_right)
    left = middle(top_left, bottom_left)
    top = middle(top_left, top_right)
    bottom = middle(bottom_left, bottom_right)
    # A quadratic curve reaches half way to its control point.
    return (
        f"M{top_left[0]:.1f} {top_left[1]:.1f}"
        f"Q{top[0]:.1f} {top[1] + 2 * top_dip:.1f} {top_right[0]:.1f} {top_right[1]:.1f}"
        f"Q{right[0] - 2 * waist:.1f} {right[1]:.1f} {bottom_right[0]:.1f} {bottom_right[1]:.1f}"
        f"Q{bottom[0]:.1f} {bottom[1] - 2 * bottom_dip:.1f} "
        f"{bottom_left[0]:.1f} {bottom_left[1]:.1f}"
        f"Q{left[0] + 2 * waist:.1f} {left[1]:.1f} {top_left[0]:.1f} {top_left[1]:.1f}Z"
    )


def stem(x, width, top=0.0, bottom=CAP, top_flare=FLARE, bottom_flare=FLARE):
    upper, lower = width / 2 + top_flare, width / 2 + bottom_flare
    return cut(
        (x - upper, top), (x + upper, top), (x + lower, bottom), (x - lower, bottom), FLARE * 0.7
    )


def beam(top, bottom, waist=FLARE * 0.6, top_dip=DIP, bottom_dip=DIP):
    """A leaning cut. `top` and `bottom` are (left x, right x, y)."""
    return cut(
        (top[0], top[2]), (top[1], top[2]), (bottom[1], bottom[2]), (bottom[0], bottom[2]),
        waist, top_dip, bottom_dip,
    )


def bowl(start, end, flare_start=0.0, flare_end=0.0):
    """Part of a round letter, from one angle to another (degrees, clockwise from the right)."""
    radius = CAP / 2 + 12
    centre = (radius, CAP / 2)
    outer, inner = [], []
    steps = 180
    for step in range(steps + 1):
        share = step / steps
        angle = math.radians(start + (end - start) * share)
        # Stress leans a little, as a broad pen held at an angle leaves it.
        stress = abs(math.cos(angle - math.radians(12)))
        width = THIN + (THICK + 6 - THIN) * stress**1.6
        width += flare_start * max(0.0, 1 - share / 0.14) ** 2
        width += flare_end * max(0.0, 1 - (1 - share) / 0.14) ** 2
        outer.append((centre[0] + radius * math.cos(angle), centre[1] + radius * math.sin(angle)))
        inside = radius - width
        inner.append((centre[0] + inside * math.cos(angle), centre[1] + inside * math.sin(angle)))
    return outer, inner


def polygon(points):
    return "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in points) + "Z"


def letter_n():
    left, right = 74.0, 560.0
    return [
        stem(left, THIN, top=40, top_flare=0),
        stem(right, THIN, bottom=CAP - 10, bottom_flare=-4),
        beam((left - 62, left + 58, 0), (right - 26, right + 20, CAP + 12), 10, DIP, 0),
    ], right + 58


def letter_o():
    outer, inner = bowl(0, 360)
    return [polygon(outer) + polygon(list(reversed(inner)))], CAP + 24


def letter_c():
    outer, inner = bowl(-46, -314, 40, 26)
    return [polygon(outer + list(reversed(inner)))], CAP - 78


def letter_g():
    outer, inner = bowl(-46, -308, 40, 0)
    return [polygon(outer + list(reversed(inner))), stem(588, THICK, 384, CAP - 58)], CAP - 26


def letter_t():
    middle = 280.0
    arm = (
        f"M{middle - 252} -3Q{middle} 5 {middle + 252} -3L{middle + 268} 112"
        f"Q{middle + 232} {THIN} {middle + 150} {THIN}L{middle - 150} {THIN}"
        f"Q{middle - 232} {THIN} {middle - 268} 112Z"
    )
    return [stem(middle, THICK, top=10, top_flare=6), arm], 2 * middle


def letter_i():
    return [stem(80, THICK)], 160


def letter_v():
    return [
        beam((4, 130, 0), (302, 356, CAP + 14), 9, DIP, 0),
        beam((552, 632, 0), (322, 352, CAP - 14), 9, DIP, 0),
    ], 636


def letter_a():
    return [
        beam((284, 314, 14), (4, 84, CAP), 9, 0),
        beam((280, 334, -14), (506, 634, CAP), 9, 0),
        "M160 470L478 470L488 506L148 506Z",
    ], 638


# --- Marks ---


def wordmark_letters():
    """The nine letters with the axis of the I at x = 0. Returns (svg body, left, right)."""
    # Each letter with the room between it and its neighbour nearer the middle.
    left = [(letter_t(), 122), (letter_c(), 62), (letter_o(), 112), (letter_n(), 132)]
    right = [(letter_v(), 104), (letter_a(), 26), (letter_g(), 92), (letter_a(), 98)]
    half_stem = THICK / 2 + FLARE

    def place(paths, x):
        return "".join(f'<path transform="translate({x:.1f} 0)" d="{path}"/>' for path in paths)

    body = [place(letter_i()[0], -80)]
    start = -half_stem
    for (paths, advance), room in left:
        start -= room + advance
        body.append(place(paths, start))
    end = half_stem
    for (paths, advance), room in right:
        end += room
        body.append(place(paths, end))
        end += advance
    return "".join(body), start, end


def light(x, y, size, glow=5.0):
    return (
        f'<circle cx="{x}" cy="{y}" r="{size * glow}" fill="url(#glow)"/>'
        f'<circle cx="{x}" cy="{y}" r="{size}" fill="{EMBER_CORE}"/>'
    )


GLOW = (
    '<defs><radialGradient id="glow">'
    f'<stop offset="0" stop-color="{EMBER_CORE}"/>'
    f'<stop offset=".18" stop-color="{EMBER}" stop-opacity=".75"/>'
    f'<stop offset="1" stop-color="{EMBER}" stop-opacity="0"/></radialGradient></defs>'
)


def svg(width, height, view, body):
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
        f'viewBox="{view}">{body}</svg>\n'
    )


def wordmark(with_light, colour=BONE):
    letters, left, right = wordmark_letters()
    # Equal room on both sides keeps the I in the middle of the picture.
    half = max(-left, right) + 10
    top = -620 if with_light else -30
    height = CAP + 40 - top
    body = (GLOW + light(0, -400, 30, 6.0)) if with_light else ""
    body += f'<g fill="{colour}">{letters}</g>'
    scale = 0.36
    view = f"{-half:.0f} {top} {2 * half:.0f} {height:.0f}"
    return svg(round(2 * half * scale), round(height * scale), view, body)


def marks(radius, heavy, faint, wide=1.0):
    """The Word on a dial: one turn is one length of the figure, so its beats fall at 0, 90, 135
    and 180 degrees, and the left half is the wait."""
    drawn = []
    for angle, weight in ((0, 1), (90, 1), (135, 0), (180, 1)):
        long, thick = (0.30, 0.115) if weight else (0.17, 0.055)
        inner, outer = radius * (1 - long * 0.45), radius * (1 + long * 0.55)
        half = radius * thick * wide / 2
        colour = heavy if weight else faint
        drawn.append(
            f'<path transform="rotate({angle})" fill="{colour}" d="M{-half * 0.72:.2f} {-inner:.2f}'
            f'L{-half:.2f} {-outer:.2f}L{half:.2f} {-outer:.2f}L{half * 0.72:.2f} {-inner:.2f}Z"/>'
        )
    return "".join(drawn)


def sign():
    body = f'<circle r="100" fill="none" stroke="{BONE}" stroke-width="2.4"/>' + marks(100, BONE, BONE)
    return svg(256, 256, "-128 -128 256 256", body)


def icon(size):
    """Small sizes leave out what would turn to mud."""
    body = GLOW.replace("</defs>", (
        '<linearGradient id="face" x1="0" y1="0" x2="1" y2="0">'
        '<stop offset="0" stop-color="#3d484d"/><stop offset="1" stop-color="#5f6c72"/>'
        "</linearGradient></defs>"
    ))
    body += '<path d="M-128 -128H128V128H-128Z" fill="#05070a"/>'
    small = size <= 32
    if small:
        body += f'<path d="M0 -84L66 112L-66 112Z" fill="{STEEL}"/>'
        return svg(size, size, "-128 -128 256 256", body + light(0, -76, 26, 2.6))
    # The Redoubt: eight miles high on a base of five and a half.
    top, foot, side = -54.0, 74.0, 43.0
    body += f'<path d="M0 {top}L{-side} {foot}L0 {foot}Z" fill="url(#face)"/>'
    body += f'<path d="M0 {top}L{side} {foot}L0 {foot}Z" fill="#2b3337"/>'
    for row in range(1, 8):
        y = top + row * (foot - top) / 8
        half = side * row / 8
        body += f'<path d="M{-half:.1f} {y:.1f}H{half:.1f}" stroke="#05070a" stroke-width="1.6"/>'
    ring = 100
    body += f'<circle r="{ring}" fill="none" stroke="{STEEL}" stroke-width="{3 if size > 64 else 5}"/>'
    body += marks(ring, BONE, BONE, 1.0 if size > 64 else 1.5)
    return svg(size, size, "-128 -128 256 256", body + light(0, top, 7.0, 4.4))


def write_ico(path, pictures):
    """An .ico is a small table followed by whole PNG files."""
    offset = 6 + 16 * len(pictures)
    table, data = b"", b""
    for size, png in pictures:
        side = size % 256  # 256 is written as 0
        table += struct.pack("<BBBBHHII", side, side, 0, 0, 1, 32, len(png), offset + len(data))
        data += png
    path.write_bytes(struct.pack("<HHH", 0, 1, len(pictures)) + table + data)


def to_png(svg_text, size=None):
    command = ["rsvg-convert", "-f", "png"]
    if size:
        command += ["-w", str(size), "-h", str(size)]
    return subprocess.run(command, input=svg_text.encode(), capture_output=True, check=True).stdout


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "wordmark.svg").write_text(wordmark(with_light=False, colour="#ffffff"))
    (OUT / "wordmark_lit.svg").write_text(wordmark(with_light=True))
    (OUT / "wordmark_lit.png").write_bytes(to_png(wordmark(with_light=True)))
    (OUT / "sign.svg").write_text(sign())
    (OUT / "icon.svg").write_text(icon(256))
    pictures = []
    for size in (16, 24, 32, 48, 64, 128, 256, 512):
        png = to_png(icon(size), size)
        (OUT / f"icon_{size}.png").write_bytes(png)
        if size <= 256:
            pictures.append((size, png))
    write_ico(OUT / "icon.ico", pictures)


if __name__ == "__main__":
    sys.exit(main())
