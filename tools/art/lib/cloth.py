"""Draping: Blender's cloth solver over a posed model, returned as a parametric sheet."""

from __future__ import annotations

import bpy
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

from . import quat
from .model import Part, dense_weights, grid_faces
from .scene import from_object, to_object


def skin(verts, weights, skel, clip_frame):
    """Linear blend skinning. clip_frame: (rot, pos) global arrays (N,4), (N,3)."""
    rest = skel.matrices(*skel.rest_global())
    pose = skel.matrices(*clip_frame)
    m = np.einsum("ij,jkl->ikl", weights, pose @ np.linalg.inv(rest))
    return np.einsum("ikl,il->ik", m[:, :3, :3], verts) + m[:, :3, 3], m


def collider(parts, skel, pose, voxel=0.02, ratio=0.35):
    """One smooth, light collision mesh from posed parts."""
    verts, faces, base = [], [], 0
    for part in parts:
        v, _ = skin(part.verts, dense_weights(part, skel), skel, pose)
        verts.append(v)
        faces.append(part.faces + base)
        base += len(v)
    obj = to_object("collider", np.vstack(verts), np.vstack(faces))
    remesh = obj.modifiers.new("r", "REMESH")
    remesh.mode, remesh.voxel_size = "VOXEL", voxel
    smooth = obj.modifiers.new("s", "SMOOTH")
    smooth.factor, smooth.iterations = 0.5, 4
    less = obj.modifiers.new("d", "DECIMATE")
    less.ratio = ratio
    out = from_object(obj)
    bpy.data.objects.remove(obj)
    return out


def drape(start, pinned, bodies, frames=60, mass=0.5, stiffness=14, bend=1.2, thickness=0.008, wind=None,
          friction=8, quality=5, self_collision=False, closed=False):
    """Let a grid of points (nu, nv, 3) fall and settle on bodies [(verts, faces)].

    closed: the last column is sewn to the first.

    pinned: boolean (nu, nv). Returns the settled grid.
    """
    nu, nv = start.shape[:2]
    scene = bpy.context.scene
    objects = []
    for k, (v, f) in enumerate(bodies):
        obj = to_object(f"collider_{k}", v, f)
        obj.modifiers.new("collision", "COLLISION")
        obj.collision.thickness_outer = thickness
        obj.collision.cloth_friction = friction
        objects.append(obj)
    quads = np.array([[i * nv + j, (i + 1) % nu * nv + j, (i + 1) % nu * nv + j + 1, i * nv + j + 1]
                      for i in range(nu if closed else nu - 1) for j in range(nv - 1)])
    sheet = to_object("sheet", start.reshape(-1, 3), quads)
    group = sheet.vertex_groups.new(name="pin")
    group.add(np.nonzero(pinned.ravel())[0].tolist(), 1.0, "REPLACE")
    mod = sheet.modifiers.new("cloth", "CLOTH")
    c = mod.settings
    c.quality, c.mass, c.air_damping = quality, mass, 1.5
    c.tension_stiffness = c.compression_stiffness = stiffness
    c.shear_stiffness, c.bending_stiffness = stiffness * 0.5, bend
    c.tension_damping = c.compression_damping = 8
    c.bending_damping = 0.8
    c.vertex_group_mass, c.pin_stiffness = "pin", 1.0
    mod.collision_settings.collision_quality = 2
    mod.collision_settings.distance_min = 0.004
    mod.collision_settings.use_self_collision = self_collision
    mod.collision_settings.self_distance_min = 0.006
    mod.point_cache.frame_start, mod.point_cache.frame_end = 1, frames
    if wind:
        bpy.ops.object.effector_add(type="WIND", location=(0, 0, 1))
        bpy.context.object.field.strength = wind
        objects.append(bpy.context.object)
    scene.frame_start, scene.frame_end = 1, frames
    for frame in range(1, frames + 1):
        scene.frame_set(frame)
    out, _ = from_object(sheet)
    for obj in objects + [sheet]:
        bpy.data.objects.remove(obj)
    return np.asarray(out, float).reshape(nu, nv, 3)


class Drape:
    """A settled sheet that can be resampled coarsely for the mesh and finely for its normals."""

    def __init__(self, grid, soften=0.6, closed=False):
        self.closed, self.margin = closed, 4 if closed else 0
        if closed:
            # Repeat a few columns on both sides so that everything runs smoothly across the seam.
            grid = np.concatenate([grid[-self.margin:], grid, grid[:self.margin + 1]])
        self.grid = np.stack([gaussian_filter(grid[..., a], soften, mode="nearest") for a in range(3)], -1)

    def at(self, u, v):
        nu, nv = self.grid.shape[:2]
        if self.closed:
            across = np.mod(u, 1.0) * (nu - 1 - 2 * self.margin) + self.margin
        else:
            across = np.clip(u, 0, 1) * (nu - 1)
        where = np.stack([across, np.clip(v, 0, 1) * (nv - 1)])
        return np.stack([map_coordinates(self.grid[..., a], where, order=3, mode="nearest") for a in range(3)], -1)

    def normal(self, u, v, eps=0.004):
        du = self.at(u + eps, v) - self.at(u - eps, v)
        dv = self.at(u, v + eps) - self.at(u, v - eps)
        return quat.normalize(np.cross(du, dv))

    def sheet(self, name, nu, nv, thickness, paint, material="main", density=1.0, u=None, v=None, flip=False, hem=None, single=False, **kwargs):
        """A closed sheet with an outside, an inside and an edge. st holds (u, v, side, 0).

        hem(u) shapes the lower edge: 1 is the full length. single: only the outside.
        """
        u = np.linspace(0, 1, nu) if u is None else np.asarray(u)
        v = np.linspace(0, 1, nv) if v is None else np.asarray(v)
        nu, nv = len(u), len(v)
        uu, vv = np.meshgrid(u, v, indexing="ij")
        if hem is not None:
            # Only the last quarter gives way to the shaped hem.
            vv = vv + (hem(uu) - 1) * np.clip((vv - .7) / .3, 0, 1)
        p, n = self.at(uu, vv), self.normal(uu, vv)
        if flip:
            n = -n
        size_u = np.linalg.norm(np.diff(p, axis=0), axis=-1).sum(0).max()
        size_v = np.linalg.norm(np.diff(p, axis=1), axis=-1).sum(1).max()
        face = grid_faces(nu, nv)
        flat, normal = p.reshape(-1, 3), n.reshape(-1, 3)
        tri = flat[face]
        if np.mean(np.sum(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]) * normal[face[:, 0]], 1)) < 0:
            face = face[:, ::-1]
        uv = np.stack([uu * size_u, vv * size_v], -1).reshape(-1, 2)
        side = lambda s: np.stack([uu, vv, np.full_like(uu, s), 0 * uu], -1).reshape(-1, 4)
        if single:
            part = Part(name, flat, face, paint, uv=uv, st=side(0), normals=normal, density=density, material=material, **kwargs)
            part.data.update(island=np.zeros(len(flat), int), drape=self, flip=flip)
            return part
        m = nu * nv
        loop = np.concatenate([np.arange(nu) * nv, (nu - 1) * nv + np.arange(1, nv),
                               np.arange(nu - 2, -1, -1) * nv + nv - 1, np.arange(nv - 2, -1, -1)])
        outer, inner = flat + normal * thickness / 2, flat - normal * thickness / 2
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(flat[loop], axis=0), axis=1))])
        middle = flat.mean(0)
        out_dir = quat.normalize(np.cross(np.gradient(flat[loop], axis=0), normal[loop]))
        if np.mean(np.sum(out_dir * (flat[loop] - middle), 1)) < 0:
            out_dir = -out_dir
        verts = np.vstack([outer, inner, outer[loop], inner[loop]])
        normals = np.vstack([normal, -normal, quat.normalize(out_dir + normal[loop] * .5), quat.normalize(out_dir - normal[loop] * .5)])
        rim_st = side(2)[loop]
        ring = grid_faces(2, len(loop)) + 2 * m
        tri = verts[ring]
        if np.mean(np.sum(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]) * normals[ring[:, 0]], 1)) < 0:
            ring = ring[:, ::-1]
        part = Part(name, verts, np.vstack([face, face[:, ::-1] + m, ring]), paint,
                    uv=np.vstack([uv, uv, np.stack([run, 0 * run], 1), np.stack([run, 0 * run + thickness], 1)]),
                    st=np.vstack([side(0), side(1), rim_st, rim_st]), normals=normals, density=density,
                    material=material, **kwargs)
        part.data["island"] = np.concatenate([np.zeros(m, int), np.ones(m, int), np.full(2 * len(loop), 2)])
        part.data["drape"], part.data["flip"] = self, flip
        return part
