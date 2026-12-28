"""Build Noctivaga's characters and props from code.

    python tools/art/build.py --m2m PATH/TO/mesh2motion/static/assets [--only wanderer,night_hound] [--draft]

Needs Blender as a Python module and the packages in tools/art/requirements.txt.
Every model is written to assets/models/<name>/ (props to assets/models/props/).
"""

from __future__ import annotations

import argparse
import importlib
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE))

CHARACTERS = ("wanderer",)
PROPS = ("diskos",)


def build(name, args):
    from lib import pipeline

    if name in PROPS:
        pipeline.prop(importlib.import_module(f"props.{name}"), name, ROOT, draft=args.draft)
    else:
        module = importlib.import_module(f"characters.{name}")
        pipeline.character(module, name, Path(args.m2m), ROOT, draft=args.draft, motion_only=args.motion_only)


def main():
    options = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    options.add_argument("--m2m", required=True, help="the static/assets folder of a Mesh2Motion checkout")
    options.add_argument("--only", default="", help="comma-separated names; default is everything")
    options.add_argument("--draft", action="store_true", help="small textures, few samples")
    options.add_argument("--motion-only", action="store_true", help="reuse the cached mesh and textures, rebuild clips")
    args = options.parse_args()
    wanted = [n for n in args.only.split(",") if n] or [*PROPS, *CHARACTERS]
    for name in wanted:
        start = time.time()
        build(name, args)
        print(f"[art] {name}: {time.time() - start:.0f} s", flush=True)


if __name__ == "__main__":
    main()
