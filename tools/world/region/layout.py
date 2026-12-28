"""Reads a region layout and says in plain words what is wrong with it."""
import json
import pathlib

LAYERS = ("ash", "sand", "rock", "scree", "moss", "cracked")
EXTRAS = ("wet", "ember")
FEATURES = {
    "noise": {"scale", "amp"},
    "dunes": {"wavelength", "amp"},
    "ridge": {"points", "height", "width"},
    "valley": {"points", "depth", "width"},
    "cliff": {"points", "height"},
    "hill": {"at", "radius", "height"},
    "basin": {"at", "radius", "depth"},
    "crater": {"at", "radius", "depth"},
    "plateau": {"height"},
    "profile": {"points"},
    "terraces": {"step"},
    "path": {"id", "points"},
}
TOP = {
    "id", "size", "seed", "note", "base", "features", "surfaces", "scatter", "fire_holes", "set_pieces",
    "markers", "start", "finish", "through", "mood", "navigation", "backdrop", "border", "ground",
    "ground_shader", "backdrop_material",
}


class LayoutError(SystemExit):
    pass


def fail(where: str, what: str) -> None:
    raise LayoutError(f"layout error in {where}: {what}")


def _need(entry: dict, keys: set, where: str) -> None:
    missing = keys - entry.keys()
    if missing:
        fail(where, f"missing {', '.join(sorted(missing))}")


def load(path: pathlib.Path) -> dict:
    try:
        layout = json.loads(path.read_text())
    except json.JSONDecodeError as error:
        fail(path.name, f"not valid JSON, line {error.lineno}: {error.msg}")
    unknown = {k for k in layout if not k.startswith("_")} - TOP
    if unknown:
        fail(path.name, f"unknown keys {', '.join(sorted(unknown))}; allowed: {', '.join(sorted(TOP))}")
    _need(layout, {"id", "size", "seed"}, path.name)
    for side in layout["size"]:
        if side % 64:
            fail("size", f"{side} is not a multiple of 64 m (the chunk size)")
    for index, feature in enumerate(layout.get("features", [])):
        kind = feature.get("type")
        if kind not in FEATURES:
            fail(f"features[{index}]", f"unknown type {kind!r}; allowed: {', '.join(FEATURES)}")
        _need(feature, FEATURES[kind], f"features[{index}] ({kind})")
    for index, rule in enumerate(layout.get("surfaces", [])):
        if rule.get("layer") not in LAYERS + EXTRAS:
            fail(f"surfaces[{index}]", f"layer must be one of {', '.join(LAYERS + EXTRAS)}")
    half = [s / 2 for s in layout["size"]]
    for group in ("fire_holes", "set_pieces", "markers"):
        for entry in layout.get(group, []):
            _need(entry, {"at"}, group)
            x, z = entry["at"]
            if abs(x) > half[0] or abs(z) > half[1]:
                if group != "set_pieces":
                    fail(f"{group} {entry.get('id', '')}", f"{entry['at']} lies outside the region")
    names = {m["id"] for m in layout.get("markers", [])}
    for key in ("start", "finish"):
        if key in layout and layout[key] not in names:
            fail(key, f"no marker called {layout[key]!r}")
    for name in layout.get("through", []):
        if name not in names | {f.get("id") for f in layout.get("fire_holes", [])}:
            fail("through", f"no marker or fire-hole called {name!r}")
    return layout
