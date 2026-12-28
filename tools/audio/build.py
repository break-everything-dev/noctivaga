#!/usr/bin/env python3
"""Render the game's audio. Everything is reproducible from here.

    build.py music [cue ...]      sfx [id ...]      ambience [id ...]      data
Needs NOCT_VSCO=<path to a VSCO 2 CE checkout>. See docs/AUDIO.md.
"""

from __future__ import annotations

import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lib.core import CACHE, REPO  # noqa: E402

DATA = REPO / "data" / "audio"


def merge(path: Path, key: str, rows: list[dict]) -> None:
    """Replace the rendered entries of a data file and leave hand-tuned fields of the others alone."""
    doc = json.loads(path.read_text()) if path.exists() else {key: {}}
    for r in rows:
        doc[key][r.pop("id")] = r
    doc[key] = dict(sorted(doc[key].items()))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(doc, indent=1, ensure_ascii=False) + "\n")


def music(names):
    from score import cues

    for name, make in cues().items():
        if names and name not in names:
            continue
        t = time.time()
        row = make().render().finish()
        merge(DATA / "music.json", "cues", [row])
        print(f"  {time.time() - t:.0f} s", flush=True)


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in ("music", "sfx", "ambience"):
        raise SystemExit(__doc__)
    if sys.argv[1] == "music":
        music(sys.argv[2:])
    else:
        import importlib

        importlib.import_module("sfx").build(sys.argv[1], sys.argv[2:])


if __name__ == "__main__":
    main()
