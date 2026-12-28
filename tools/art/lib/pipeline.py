"""The steps shared by every character: build, paint, animate, export."""

from __future__ import annotations

import json
import pickle
import time

from . import human_rig, paint
from .scene import reset

_clock = [time.time()]


def lap(what):
    """Print how long the last step took."""
    now = time.time()
    print(f"[art]   {what}: {now - _clock[0]:.1f} s", flush=True)
    _clock[0] = now


def character(module, name, m2m, root, draft=False, motion_only=False):
    """module needs build(skel) -> Model, SHADERS, MATERIALS and motion(skel, m2m) -> dict.

    The finished mesh is cached under .godot-independent build/, so clips can be
    reworked without painting again.
    """
    folder = root / "assets/models" / name
    cache = root / "build/art" / f"{name}.pickle"
    make_skeleton = getattr(module, "skeleton", human_rig.skeleton)
    if motion_only and cache.exists():
        model = pickle.loads(cache.read_bytes())
    else:
        reset()
        skel = make_skeleton(m2m)
        lap("start")
        model = module.build(skel)
        lap("sculpt")
        model.finish(shape=getattr(module, "PACK", "CONCAVE"))
        lap("atlas")
        settings = dict(getattr(module, "TEXTURES", {}))
        sizes = settings.pop("sizes", {"emission": 1024})
        settings.setdefault("size", 2048)
        if draft:
            settings.update(size=1024, samples=8, bake_size=512)
            sizes = {}
        if hasattr(module, "bake_pose"):
            settings["verts"] = module.bake_pose(model)
        images = paint.paint(model, module.SHADERS, **settings)
        lap("paint")
        model.textures = paint.save(images, folder, name, sizes)
        if hasattr(module, "proportions"):
            model.warp(module.proportions)
        for part in model.parts:
            part.form, part.data = None, {}
        cache.parent.mkdir(parents=True, exist_ok=True)
        cache.write_bytes(pickle.dumps(model))
    motion, speeds, windows = {}, {}, {}
    if hasattr(module, "motion"):
        motion, speeds, *rest = module.motion(model, m2m)
        windows = rest[0] if rest else {}
        lap("motion")
    tuning = root / "data/tuning"
    if speeds:
        merge_json(tuning / "anim_speeds.json", name, speeds)
    if windows:
        merge_json(tuning / "strike_windows.json", name, windows)
    materials = {k: dict(v, textures=model.textures) for k, v in module.MATERIALS.items()}
    for options in materials.values():
        if not any(options.get("emissive", (0,))):
            options["textures"] = {k: v for k, v in model.textures.items() if k != "emission"}
    model.export(folder / f"{name}.glb", materials, motion)
    print(f"[art] {name}: {len(model.f)} triangles, {len(motion)} clips", flush=True)
    return model


def prop(module, name, root, draft=False):
    """A static model with its own textures and moving nodes: module needs build(add), SHADERS, MATERIALS and NODES."""
    parts, owner = [], []

    def add(part, node):
        parts.append(part)
        owner.append(node)
        return part

    reset()
    module.build(add)
    _paint_static(name, root, parts, module.SHADERS, module.MATERIALS, dict(module.TEXTURES), draft, module.NODES, owner)


def thing(make, name, root, draft=False, *args):
    """A small sculpted prop: make() returns (parts, shaders, options)."""
    reset()
    parts, shaders, options = make(*args)
    surface = {k: options.pop(k) for k in ("emissive", "strength", "metallic", "double_sided") if k in options}
    surface.pop("metallic", None)
    _paint_static(name, root, parts, shaders, {"main": surface}, options, draft)


def _paint_static(name, root, parts, shaders, materials, settings, draft, nodes=None, owner=None):
    from .model import Model

    lap("start")
    folder = root / "assets/models/props"
    model = Model(name)
    model.parts = parts
    model.finish(shape="CONVEX")
    lap("model")
    sizes = settings.pop("sizes", {"emission": 1024})
    settings.setdefault("size", 1024)
    settings["bake_size"] = min(settings["size"], 1024)
    if draft:
        settings.update(size=1024, samples=8, bake_size=512)
        sizes = {}
    textures = paint.save(paint.paint(model, shaders, **settings), folder, name, sizes)
    materials = {k: dict(v, textures=textures) for k, v in materials.items()}
    nodes = nodes or {name + "_mesh": (None, (0, 0, 0))}
    model.export_nodes(folder / f"{name}.glb", materials, nodes, owner or [name + "_mesh"] * len(parts))
    print(f"[art] {name}: {len(model.f)} triangles", flush=True)


def kit(make, name, root):
    """Architecture and machines on the shared materials."""
    from .kit import Kit

    reset()
    lap("start")
    k = Kit(name)
    make(k)
    count = k.export(root / "assets/models/props", reach=2.5 if name in ("great_gate", "gate_hall", "weapon_ancient", "kiln", "tower_room") else .8)
    lap(name)
    print(f"[art] {name}: {count} triangles", flush=True)


def merge_json(path, name, values):
    """Update one model's entry in a shared tuning file."""
    path.parent.mkdir(parents=True, exist_ok=True)
    data = json.loads(path.read_text()) if path.exists() else {}
    data[name] = values
    path.write_text(json.dumps(dict(sorted(data.items())), indent="\t", ensure_ascii=False) + "\n")
