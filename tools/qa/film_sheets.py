#!/usr/bin/env python3
"""Joins the stills of tools/qa/film.sh into contact sheets of 3 by 4.

Under every picture stands a strip: where and when it is, how the player fares, and what he
hears. Usage: film_sheets.py FILM_DIR
"""

import json
import sys
import textwrap
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

COLUMNS, ROWS = 3, 4
WIDTH = 640  # of one picture on the sheet
STRIP = 74
FONT = Path(__file__).parents[2] / "assets/fonts/proza_libre_regular.ttf"
PAPER, INK, FAINT, WARNING = "#14120f", "#e9e1cf", "#a09880", "#e08a5a"
WIDEST = 92  # characters in a line of the strip


def head_of(note: dict) -> str:
    """Time, place and state in one line."""
    parts = [f"{note['t']:.0f}s", note["chapter"], note["checkpoint"] or "start"]
    parts.append(f"vigour {note['vigour']}")
    parts.append(f"Diskos {note['charge']}{' spinning' if note['spinning'] else ''}")
    parts.append(f"lit {note['lit']}")
    if note["scene"]:
        parts.append("SCENE")
    return "  ".join(parts)


def draw_strip(draw: ImageDraw.ImageDraw, corner: tuple, note: dict, font) -> None:
    """Writes the four lines under a picture."""
    left, top = corner[0] + 6, corner[1] + 3
    draw.text((left, top), head_of(note), INK, font)
    if note["hunted_by"]:
        draw.text((left + WIDTH - 90, top), f"hunted x{note['hunted_by']}", WARNING, font)
    said = note["speech"] or (f"HINT {note['hint']}" if note["hint"] else "")
    for index, line in enumerate(textwrap.wrap(said, WIDEST)[:2]):
        draw.text((left, top + 17 * (index + 1)), line, INK, font)
    sounds = ", ".join(note["heard"]) or "no sounds"
    heard = f"music {note['music'] or 'none'}; {note['ambience'] or 'no bed'}; {sounds}"
    draw.text((left, top + 51), textwrap.shorten(heard, WIDEST + 6, placeholder=" ..."), FAINT, font)


def main() -> int:
    """Reads film.jsonl and writes sheet_01.png and so on beside it."""
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    folder = Path(sys.argv[1])
    lines = (folder / "film.jsonl").read_text(encoding="utf-8").splitlines()
    notes = [json.loads(line) for line in lines]
    font = ImageFont.truetype(str(FONT), 13)
    for start in range(0, len(notes), COLUMNS * ROWS):
        page = notes[start : start + COLUMNS * ROWS]
        first = Image.open(folder / page[0]["file"])
        height = round(WIDTH * first.height / first.width)
        rows = -(-len(page) // COLUMNS)
        sheet = Image.new("RGB", (WIDTH * COLUMNS, (height + STRIP) * rows), PAPER)
        draw = ImageDraw.Draw(sheet)
        for index, note in enumerate(page):
            corner = (index % COLUMNS * WIDTH, index // COLUMNS * (height + STRIP))
            picture = Image.open(folder / note["file"]).convert("RGB")
            sheet.paste(picture.resize((WIDTH, height), Image.Resampling.LANCZOS), corner)
            draw_strip(draw, (corner[0], corner[1] + height), note, font)
        sheet.save(folder / f"sheet_{start // (COLUMNS * ROWS) + 1:02}.png")
    print(f"{len(notes)} stills in {folder}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
