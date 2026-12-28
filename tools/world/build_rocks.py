"""Turn scanned rocks into game meshes (run with a Python that has bpy).

Usage: build_rocks.py CACHE_DIR REPO_ROOT WORK_DIR [name ...]

For each entry of rocks.json: import the scan, join, decimate to its budget,
drop the origin to the foot, and write WORK_DIR/<name>.glb (geometry only).
Colour, normal and occlusion are packed into one texture per rock:
  r = neutralised luminance, g and b = tangent normal, a = roughness x occlusion
so a whole boulder field costs one texture fetch per pixel. The Godot side
(meshes_to_res.gd) then adds LODs and saves assets/models/scatter/<name>.res.
"""
import json
import pathlib
import sys

import bpy
import numpy as np
from PIL import Image

RES = 1024


def clear() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def image(path: pathlib.Path, mode: str) -> np.ndarray:
    return np.asarray(Image.open(path).convert(mode).resize((RES, RES), Image.LANCZOS), np.float32) / 255.0


def pack(folder: pathlib.Path, target: pathlib.Path) -> None:
    textures = folder / "textures"
    colour = image(next(textures.glob("*diff*")), "RGB")
    normal = image(next(textures.glob("*nor_gl*")), "RGB")
    arm_file = next(textures.glob("*arm*"), None)
    if arm_file is not None:
        arm = image(arm_file, "RGB")
        occlusion, rough = arm[..., 0], arm[..., 1]
    else:
        rough = image(next(textures.glob("*rough*")), "L")
        occlusion = np.ones_like(rough)
    luma = colour @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    lo, hi = np.percentile(luma, (0.5, 99.5))
    luma = np.clip((luma - lo) / max(hi - lo, 1e-3), 0.0, 1.0)
    luma = np.clip(0.5 + (luma - luma.mean()) * 0.85, 0.02, 1.0)
    packed = np.dstack([luma, normal[..., 0], normal[..., 1], occlusion * (0.35 + 0.65 * rough)])
    target.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((packed * 255.0 + 0.5).astype(np.uint8), "RGBA").save(
        target, "WEBP", quality=92, alpha_quality=85, method=6, exact=True
    )


def build(name: str, spec: dict, cache: pathlib.Path, work: pathlib.Path) -> None:
    clear()
    folder = cache / "models" / spec["source"]
    bpy.ops.import_scene.gltf(filepath=str(folder / f"{spec['source']}.gltf"))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    # Some scans hold several LODs or variants: the densest one is the source.
    meshes.sort(key=lambda o: len(o.data.polygons), reverse=True)
    obj = meshes[0]
    for other in list(bpy.context.scene.objects):
        if other is not obj:
            if obj.parent is other:
                matrix = obj.matrix_world.copy()
                obj.parent = None
                obj.matrix_world = matrix
            bpy.data.objects.remove(other, do_unlink=True)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    # Weld the UV splits so that decimation does not open cracks.
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=1e-5)
    bpy.ops.object.mode_set(mode="OBJECT")
    triangles = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    if triangles > spec["triangles"]:
        modifier = obj.modifiers.new("budget", "DECIMATE")
        modifier.ratio = spec["triangles"] / triangles
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.ops.object.shade_smooth()
    points = np.array([v.co[:] for v in obj.data.vertices])
    if "longest" in spec:
        factor = spec["longest"] / (points.max(0) - points.min(0)).max()
        points *= factor
        for vertex, point in zip(obj.data.vertices, points):
            vertex.co = point
    low, high = points.min(0), points.max(0)
    shift = np.array([(low[0] + high[0]) / 2, (low[1] + high[1]) / 2, low[2] + (high[2] - low[2]) * spec["sink"]])
    for vertex in obj.data.vertices:
        vertex.co = [vertex.co[i] - shift[i] for i in range(3)]
    obj.name = obj.data.name = name
    obj.data.materials.clear()
    bpy.ops.export_scene.gltf(
        filepath=str(work / f"{name}.glb"), export_format="GLB", export_materials="NONE",
        export_tangents=False, use_selection=True,
    )
    print("ROCK", name, triangles, "->", len(obj.data.polygons), "size", np.round(high - low, 2))


def main() -> None:
    cache, root, work = (pathlib.Path(a) for a in sys.argv[1:4])
    only = sys.argv[4:]
    work.mkdir(parents=True, exist_ok=True)
    kit = json.loads((pathlib.Path(__file__).parent / "rocks.json").read_text())["rocks"]
    for name, spec in kit.items():
        if only and name not in only:
            continue
        if "share" not in spec:
            pack(cache / "models" / spec["source"], root / "assets/models/scatter" / f"{name}.webp")
        build(name, spec, cache, work)


if __name__ == "__main__":
    main()
