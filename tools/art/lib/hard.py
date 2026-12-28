"""Hard-surface modelling: cages of flat planes, thickened, bevelled and given weighted normals."""

from __future__ import annotations

import bpy
import numpy as np

from .model import Part
from .scene import to_object


def mirror_cage(points, faces):
    """Complete a +X half cage. points: {name: (x, y, z)}; names on the mid-line have x == 0."""
    index, verts, out = {}, [], []
    for name, p in points.items():
        index[name] = len(verts)
        verts.append(p)
        if abs(p[0]) > 1e-9:
            index[name + "'"] = len(verts)
            verts.append((-p[0], p[1], p[2]))
        else:
            index[name + "'"] = index[name]
    for f in faces:
        out.append([index[n] for n in f])
        twin = [index[n + "'"] for n in f][::-1]
        if set(twin) != set(out[-1]):
            out.append(twin)
    return np.array(verts, float), out


def finish(obj, thickness=0.0, bevel=0.003, segments=2, angle=22, subdivide=0, offset=-1.0):
    """Apply solidify, bevel, weighted normals and triangulation; return numpy arrays (Y-up)."""
    if subdivide:
        mod = obj.modifiers.new("sub", "SUBSURF")
        mod.subdivision_type, mod.levels, mod.render_levels = "SIMPLE", subdivide, subdivide
    if thickness:
        mod = obj.modifiers.new("solid", "SOLIDIFY")
        mod.thickness, mod.offset, mod.use_even_offset = thickness, offset, True
    if bevel:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width, mod.segments = bevel, segments
        mod.limit_method, mod.angle_limit = "ANGLE", np.radians(angle)
        mod.harden_normals = True
    for poly in obj.data.polygons:
        poly.use_smooth = True
    mod = obj.modifiers.new("weighted", "WEIGHTED_NORMAL")
    mod.keep_sharp, mod.weight = True, 80
    mod = obj.modifiers.new("tri", "TRIANGULATE")
    mod.keep_custom_normals = True
    graph = bpy.context.evaluated_depsgraph_get()
    data = bpy.data.meshes.new_from_object(obj.evaluated_get(graph))
    n = len(data.loops)
    index, normal = np.empty(n, np.int32), np.empty(n * 3, np.float32)
    data.loops.foreach_get("vertex_index", index)
    data.corner_normals.foreach_get("vector", normal)
    co = np.empty(len(data.vertices) * 3, np.float32)
    data.vertices.foreach_get("co", co)
    co, normal = co.reshape(-1, 3).astype(float), normal.reshape(-1, 3).astype(float)
    uv = None
    if data.uv_layers:
        uv = np.empty(n * 2, np.float32)
        data.uv_layers.active.data.foreach_get("uv", uv)
        uv = uv.reshape(-1, 2)
    material = np.empty(len(data.polygons), np.int32)
    data.polygons.foreach_get("material_index", material)
    # Split where custom normals differ.
    key = np.concatenate([index[:, None], np.round(normal * 200).astype(int)], 1)
    _, first, inverse = np.unique(key, axis=0, return_index=True, return_inverse=True)
    y_up = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)
    bpy.data.meshes.remove(data)
    return dict(verts=y_up(co)[index[first]], normals=y_up(normal[first]),
                faces=inverse.reshape(-1, 3), uv=uv, material=material)


def cage_part(name, verts, faces, paint, **kwargs):
    """A Part from a polygon cage; keyword arguments split between finish() and Part."""
    keys = ("thickness", "bevel", "segments", "angle", "subdivide", "offset")
    options = {k: kwargs.pop(k) for k in keys if k in kwargs}
    obj = to_object(name, verts, faces)
    made = finish(obj, **options)
    bpy.data.objects.remove(obj)
    return Part(name, made["verts"], made["faces"], paint, normals=made["normals"], **kwargs)
