#!/usr/bin/env python3
"""First half of the region builder: layout JSON in, height field, masks and placements out.

Usage: bake_region.py REPO_ROOT REGION_ID WORK_DIR [--check]

Run it through build_region.sh, which hands WORK_DIR to Godot to be assembled
into scenes. With --check nothing but the walk report and the map is written.
Exits with 1 when the finish cannot be reached on foot.
"""
import argparse
import json
import pathlib
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from region import backdrop, layout, preview, scatter, terrain, walk  # noqa: E402


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=pathlib.Path)
    parser.add_argument("region")
    parser.add_argument("work", type=pathlib.Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    plan = layout.load(args.root / "data/regions" / f"{args.region}.json")
    kit = json.loads((args.root / "data/world/scatter_kit.json").read_text())
    out = args.work / args.region
    out.mkdir(parents=True, exist_ok=True)

    land = terrain.Land(plan)
    land.build()
    land.derive()
    land.paint()
    placed = scatter.Scatter(land, kit)
    placed.run()
    report = walk.check(land, placed.solid)
    preview.draw(land, placed, report, out / "map.png")

    steep = float((land.slope >= walk.MAX_SLOPE).mean() * 100)
    print(f"{args.region}: {plan['size'][0]} x {plan['size'][1]} m, height {land.height.min():.1f} to {land.height.max():.1f} m, {steep:.0f}% too steep to walk")
    for leg in report["legs"]:
        print(f"  {leg['from']} -> {leg['to']}: {leg['metres']} m, jog {leg['jog_s']} s, walk {leg['walk_s']} s")
    for note in report.get("notes", []):
        print("  note:", note)
    for problem in report["problems"]:
        print("  PROBLEM:", problem)
    print("  map:", out / "map.png")
    if args.check:
        sys.exit(0 if report["ok"] else 1)

    land.height.astype("<f4").tofile(out / "height.f32")
    to_byte = lambda a: np.clip(np.round(a * 255), 0, 255).astype(np.uint8)  # noqa: E731
    shape = np.dstack([to_byte(land.normal_x * 0.5 + 0.5), to_byte(land.normal_z * 0.5 + 0.5), to_byte(land.occlusion), to_byte(land.path_mask)])
    shape.tofile(out / "shape.rgba")
    np.dstack([to_byte(land.layers[n]) for n in ("sand", "rock", "scree", "moss")]).tofile(out / "control_a.rgba")
    np.dstack(
        [to_byte(land.layers["cracked"]), to_byte(land.extras["wet"]), to_byte(land.extras["ember"]), to_byte(placed.cover)]
    ).tofile(out / "control_b.rgba")
    land.surface_index().tofile(out / "surface.u8")
    (to_byte(placed.cover)).tofile(out / "cover.u8")
    items = {}
    for name, rows in placed.placed.items():
        rows = np.concatenate(rows)
        rows.astype("<f4").tofile(out / f"scatter_{name}.f32")
        items[name] = len(rows)
    far = plan.get("backdrop")
    if far is not None:
        mesh = backdrop.build(land, far)
        mesh["pos"].astype("<f4").tofile(out / "backdrop_pos.f32")
        mesh["tri"].astype("<i4").tofile(out / "backdrop_tri.i32")
        mesh["away"].astype("<f4").tofile(out / "backdrop_away.f32")
        mesh["teeth"].astype("<f4").tofile(out / "backdrop_teeth.f32")
    spots = {}
    for group in ("fire_holes", "set_pieces", "markers"):
        for entry in plan.get(group, []):
            entry["y"] = round(float(land.sample(land.height, [entry["at"]])[0]), 3)
        spots[group] = plan.get(group, [])
    meta = {
        "id": plan["id"], "size": plan["size"], "mood": plan.get("mood", ""), "navigation": plan.get("navigation", {}),
        "ground_shader": plan.get("ground_shader", ""), "backdrop_material": plan.get("backdrop_material", ""),
        "scatter": items, "backdrop": far is not None, "legs": report["legs"], "route": report["route"],
        "height_range": [float(land.height.min()), float(land.height.max())], **spots,
        "paths": {
            name: np.column_stack([p["curve"], land.sample(land.height, p["curve"])])[::4].round(2).tolist()
            for name, p in land.paths.items()
        },
    }
    (out / "meta.json").write_text(json.dumps(meta))
    if not report["ok"]:
        sys.exit(1)


if __name__ == "__main__":
    main()
