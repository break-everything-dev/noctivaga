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
import traceback
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE))

# In this order: some props are made from finished characters.
CHARACTERS = ("wanderer", "wanderer_plain", "night_hound", "humpt_man", "silent_one", "naani", "mirdath", "monstruwacan", "watchman", "youth", "giant")
KIT = {
    "rooms": ("tower_room", "great_gate", "gate_hall", "lift", "door_lesser", "kiln"),
    "machines": ("spy_glass", "instruments_a", "instruments_b", "instruments_c", "instruments_d", "conduit", "moving_road", "diskos_stand", "weapon_ancient", "meadow_gate", "bier"),
}
RUINS = tuple(f"ruin_{c}" for c in "abcdef")
THINGS = ("fire_hole", "scrip", "cloak_bundle", "stone_throwable", "slate", "sun_drawing", "stone_of_cities", "bier_garment")
PIECES = ("armour_empty", "statue")
EVERYTHING = ("diskos", "kit", *CHARACTERS, *KIT["rooms"], *RUINS, *KIT["machines"], *THINGS, *PIECES)


def build(name, args):
    from lib import pipeline

    m2m, props = Path(args.m2m), ROOT / "assets/models/props"
    if name in CHARACTERS:
        module = importlib.import_module(f"characters.{name}")
        pipeline.character(module, name, m2m, ROOT, draft=args.draft, motion_only=args.motion_only)
    elif name == "diskos":
        pipeline.prop(importlib.import_module("props.diskos"), name, ROOT, draft=args.draft)
    elif name == "kit":
        from props import kit_textures

        kit_textures.build(props)
    elif name in RUINS:
        from props import rooms

        pipeline.kit(rooms.ruin(RUINS.index(name)), name, ROOT)
    elif name in THINGS:
        from props import things

        pipeline.thing(things.THINGS[name], name, ROOT, args.draft)
    elif name == "armour_empty":
        from props import pieces

        pipeline.reset()
        pieces.armour_empty(ROOT, props)
    elif name == "statue":
        from props import pieces

        pipeline.thing(pieces.statue, name, ROOT, args.draft, ROOT, m2m)
    else:
        home = next((m for m, names in KIT.items() if name in names), None)
        if home is None:
            raise SystemExit(f"[art] nothing is called {name}; there are: {', '.join(EVERYTHING)}")
        pipeline.kit(getattr(importlib.import_module(f"props.{home}"), name), name, ROOT)


def main():
    options = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    options.add_argument("--m2m", required=True, help="the static/assets folder of a Mesh2Motion checkout")
    options.add_argument("--only", default="", help="comma-separated names; default is everything")
    options.add_argument("--draft", action="store_true", help="small textures, few samples")
    options.add_argument("--motion-only", action="store_true", help="reuse the cached mesh and textures, rebuild clips")
    args = options.parse_args()
    wanted = [n for n in args.only.split(",") if n] or list(EVERYTHING)
    failed = []
    for name in wanted:
        start = time.time()
        try:
            build(name, args)
        except Exception:  # one broken model must not cost a night of baking
            traceback.print_exc()
            failed.append(name)
        print(f"[art] {name}: {time.time() - start:.0f} s", flush=True)
    if failed:
        raise SystemExit(f"[art] failed: {', '.join(failed)}")


if __name__ == "__main__":
    main()
