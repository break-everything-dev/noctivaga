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
        model.finish()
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
    """module needs build(add), SHADERS, MATERIALS and NODES; the result goes to assets/models/props."""
    from .model import Model

    folder = root / "assets/models/props"
    reset()
    lap("start")
    model, owner = Model(name), []

    def add(part, node):
        owner.append(node)
        return model.add(part)

    module.build(add)
    model.finish(shape="CONVEX")
    lap("model")
    settings = dict(getattr(module, "TEXTURES", {}))
    sizes = settings.pop("sizes", {"emission": 1024})
    settings.setdefault("size", 1024)
    if draft:
        settings.update(size=1024, samples=8, bake_size=512)
        sizes = {}
    textures = paint.save(paint.paint(model, module.SHADERS, **settings), folder, name, sizes)
    materials = {k: dict(v, textures=textures) for k, v in module.MATERIALS.items()}
    model.export_nodes(folder / f"{name}.glb", materials, module.NODES, owner)
    print(f"[art] {name}: {len(model.f)} triangles", flush=True)


def merge_json(path, name, values):
    """Update one model's entry in a shared tuning file."""
    path.parent.mkdir(parents=True, exist_ok=True)
    data = json.loads(path.read_text()) if path.exists() else {}
    data[name] = values
    path.write_text(json.dumps(dict(sorted(data.items())), indent="\t", ensure_ascii=False) + "\n")
