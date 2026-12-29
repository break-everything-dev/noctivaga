"""UV islands: planar metres for parametric sheets, Blender's unwrap for sculpts, one atlas for all."""

from __future__ import annotations

import bpy
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

from .scene import select_only


def _object(name, verts, faces, uv=None):
    data = bpy.data.meshes.new(name)
    data.vertices.add(len(verts))
    data.vertices.foreach_set("co", np.asarray(verts, np.float32).ravel())
    data.loops.add(faces.size)
    data.loops.foreach_set("vertex_index", faces.astype(np.int32).ravel())
    data.polygons.add(len(faces))
    data.polygons.foreach_set("loop_start", np.arange(len(faces), dtype=np.int32) * 3)
    data.update(calc_edges=True)
    layer = data.uv_layers.new(name="UVMap")
    if uv is not None:
        layer.data.foreach_set("uv", np.asarray(uv, np.float32).ravel())
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _read(obj):
    uv = np.empty(len(obj.data.loops) * 2, np.float32)
    obj.data.uv_layers.active.data.foreach_get("uv", uv)
    return uv.reshape(-1, 3, 2)


def patch(faces, inside):
    """The biggest connected piece of the faces that lie `inside`."""
    pairs = np.concatenate([faces[inside][:, [0, 1]], faces[inside][:, [1, 2]]])
    n = faces.max() + 1
    _, piece = connected_components(coo_matrix((np.ones(len(pairs)), pairs.T), (n, n)), directed=False)
    return inside & (piece[faces[:, 0]] == np.bincount(piece[faces[inside][:, 0]]).argmax())


def _select(obj, chosen):
    """Select faces, in edit mode."""
    bpy.context.tool_settings.mesh_select_mode = (False, False, True)
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.data.polygons.foreach_set("select", np.asarray(chosen, bool))
    bpy.ops.object.mode_set(mode="EDIT")


def pack(parts, margin, scale_uv=True, shape="CONCAVE"):
    """Give each part `data['split']` = (source vertex, faces, uv 0..1 with v down the image).

    data['whole'], a list of patches (masks of faces, see `patch`), has no seams inside of them: a face, a chest.
    """
    corner_uv, sizes = [], []
    for part in parts:
        if part.mirror_of is not None:
            corner_uv.append(None)
            continue
        if part.uv is None:
            obj = _object("unwrap", part.verts, part.faces)
            select_only(obj)
            bpy.ops.object.mode_set(mode="EDIT")
            whole = part.data.get("whole", [])
            for patch in whole:
                _select(obj, patch)
                bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.002)
            _select(obj, ~np.any([np.zeros(len(part.faces), bool), *whole], 0))
            bpy.ops.uv.smart_project(angle_limit=np.radians(part.data.get("seam_angle", 62)), island_margin=0.002,
                                     area_weight=0.3)
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.uv.average_islands_scale()
            bpy.ops.object.mode_set(mode="OBJECT")
            uv = _read(obj)
            bpy.data.objects.remove(obj)
        else:
            uv = np.asarray(part.uv, float)[part.faces]
        # Bring every part to metres, then apply its texel density.
        world = np.linalg.norm(np.cross(*(part.verts[part.faces[:, k]] - part.verts[part.faces[:, 0]] for k in (1, 2))), axis=1).sum()
        d1, d2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]
        flat = np.abs(d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]).sum()
        corner_uv.append(uv * np.sqrt(world / max(flat, 1e-12)) * np.sqrt(part.density))
        sizes.append(world)

    keep = [i for i, u in enumerate(corner_uv) if u is not None]
    # Shift islands apart so that the packer sees them as separate: one tile per island group.
    verts, faces, uvs, base, slide = [], [], [], 0, 0.0
    for i in keep:
        part, uv = parts[i], corner_uv[i].copy()
        island = part.data.get("island")
        if island is not None:
            for k in np.unique(island):
                pick = island[part.faces[:, 0]] == k
                uv[pick] += [slide - uv[pick][..., 0].min(), -uv[pick][..., 1].min()]
                slide += np.ptp(uv[pick][..., 0]) + 0.05
        else:
            uv += [slide - uv[..., 0].min(), -uv[..., 1].min()]
            slide += np.ptp(uv[..., 0]) + 0.05
        verts.append(part.verts)
        faces.append(part.faces + base)
        uvs.append(uv)
        base += len(part.verts)
    all_uv = np.concatenate(uvs)
    all_uv = all_uv / max(np.ptp(all_uv[..., 0]), np.ptp(all_uv[..., 1]))
    obj = _object("atlas", np.vstack(verts), np.vstack(faces), all_uv)
    select_only(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.context.scene.tool_settings.use_uv_select_sync = True
    bpy.ops.uv.pack_islands(rotate=True, rotate_method="CARDINAL", margin_method="FRACTION", margin=margin,
                            shape_method=shape, scale=scale_uv)
    bpy.ops.object.mode_set(mode="OBJECT")
    packed = _read(obj)
    bpy.data.objects.remove(obj)
    start = 0
    for i in keep:
        n = len(parts[i].faces)
        corner_uv[i] = packed[start:start + n]
        start += n
    for i, part in enumerate(parts):
        if part.mirror_of is not None:
            # Same triangles, wound the other way.
            corner_uv[i] = corner_uv[part.mirror_of][:, ::-1]
        uv = np.stack([corner_uv[i][..., 0], 1 - corner_uv[i][..., 1]], -1)
        key = np.concatenate([part.faces.reshape(-1, 1), np.round(uv.reshape(-1, 2) * 65536).astype(np.int64)], 1)
        _, first, inverse = np.unique(key, axis=0, return_index=True, return_inverse=True)
        part.data = dict(part.data, split=(part.faces.reshape(-1)[first], inverse.reshape(-1, 3), uv.reshape(-1, 2)[first]))
