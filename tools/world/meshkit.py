"""Small numpy mesh toolkit shared by the world generators: tubes, cards, surface nets, GLB output.

Vertex colour convention for everything that this folder generates:
  r = ambient occlusion, g = wind weight or part mask, b = per-part random, a = spare mask
"""
from __future__ import annotations

import json
import pathlib
import struct

import numpy as np


class Mesh:
    """Triangle soup builder. Positions are Y up, metres."""

    def __init__(self) -> None:
        self.parts: list[dict] = []
        self.count = 0

    def add(self, pos, nor, uv, col, tri) -> None:
        pos = np.asarray(pos, np.float32).reshape(-1, 3)
        n = len(pos)
        col = np.broadcast_to(np.asarray(col, np.float32), (n, 4))
        self.parts.append(
            {
                "pos": pos,
                "nor": np.asarray(nor, np.float32).reshape(-1, 3),
                "uv": np.asarray(uv, np.float32).reshape(-1, 2),
                "col": col.copy(),
                "tri": np.asarray(tri, np.uint32).reshape(-1, 3) + self.count,
            }
        )
        self.count += n

    def arrays(self) -> dict:
        return {k: np.concatenate([p[k] for p in self.parts]) for k in ("pos", "nor", "uv", "col", "tri")}

    @property
    def triangles(self) -> int:
        return sum(len(p["tri"]) for p in self.parts)


def unit(v: np.ndarray) -> np.ndarray:
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def frame(direction: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    helper = np.array([0.0, 1.0, 0.0]) if abs(direction[1]) < 0.9 else np.array([1.0, 0.0, 0.0])
    side = unit(np.cross(direction, helper))
    return side, unit(np.cross(side, direction))


def tube(mesh: Mesh, path, radii, sides: int, colour, uv_scale: float = 1.0, cap: bool = True) -> None:
    """Sweep a round section along a polyline. colour is one RGBA or one per path point."""
    path = np.asarray(path, float)
    radii = np.asarray(radii, float)
    n = len(path)
    colour = np.broadcast_to(np.asarray(colour, float), (n, 4))
    tangents = unit(np.gradient(path, axis=0))
    side, up = frame(tangents[0])
    pos, nor, uv, col = [], [], [], []
    length = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    angles = np.linspace(0, 2 * np.pi, sides + 1)
    for i in range(n):
        # Parallel transport keeps the section from twisting.
        side = unit(side - tangents[i] * np.dot(side, tangents[i]))
        up = np.cross(side, tangents[i])
        ring = np.cos(angles)[:, None] * side + np.sin(angles)[:, None] * up
        pos.append(path[i] + ring * radii[i])
        nor.append(ring)
        uv.append(np.stack([angles / (2 * np.pi), np.full(sides + 1, length[i] * uv_scale)], 1))
        col.append(np.repeat(colour[i][None], sides + 1, 0))
    tri = []
    w = sides + 1
    for i in range(n - 1):
        for j in range(sides):
            a, b = i * w + j, i * w + j + 1
            tri += [(a, b, a + w), (b, b + w, a + w)]
    base = n * w
    if cap:
        for end, sign in ((0, -1), (n - 1, 1)):
            pos.append(path[end][None])
            nor.append((tangents[end] * sign)[None])
            uv.append(np.zeros((1, 2)))
            col.append(colour[end][None])
            for j in range(sides):
                a, b = end * w + j, end * w + j + 1
                tri.append((base, a, b) if sign > 0 else (base, b, a))
            base += 1
    mesh.add(np.concatenate(pos), np.concatenate(nor), np.concatenate(uv), np.concatenate(col), tri)


def ribbon(mesh: Mesh, path, widths, across, normals, u0: float, u1: float, colours) -> None:
    """A flat strip along a path: grass blades, sprigs, hair cards."""
    path = np.asarray(path, float)
    n = len(path)
    across = np.broadcast_to(np.asarray(across, float), (n, 3))
    widths = np.asarray(widths, float)[:, None]
    left, right = path - across * widths / 2, path + across * widths / 2
    pos = np.stack([left, right], 1).reshape(-1, 3)
    nor = np.repeat(np.broadcast_to(np.asarray(normals, float), (n, 3)), 2, 0)
    v = 1.0 - np.linspace(0, 1, n)
    uv = np.stack([np.stack([np.full(n, u0), v], 1), np.stack([np.full(n, u1), v], 1)], 1).reshape(-1, 2)
    col = np.repeat(np.broadcast_to(np.asarray(colours, float), (n, 4)), 2, 0)
    tri = []
    for i in range(n - 1):
        a = i * 2
        tri += [(a, a + 1, a + 2), (a + 1, a + 3, a + 2)]
    mesh.add(pos, nor, uv, col, tri)


def surface_nets(field: np.ndarray, origin, step: float) -> tuple[np.ndarray, np.ndarray]:
    """Naive surface nets on a scalar grid indexed [x, y, z], negative inside. Returns vertices, triangles."""
    inside = field < 0
    nx, ny, nz = (s - 1 for s in field.shape)
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    count = np.zeros((nx, ny, nz), np.int8)
    for i, j, k in corners:
        count += inside[i : nx + i, j : ny + j, k : nz + k]
    active = (count > 0) & (count < 8)
    index = np.full(active.shape, -1, np.int64)
    cells = np.argwhere(active)
    index[active] = np.arange(len(cells))
    total = np.zeros((len(cells), 3))
    hits = np.zeros(len(cells))
    for a in corners:
        for axis in range(3):
            if a[axis] == 1:
                continue
            b = list(a)
            b[axis] = 1
            fa = field[cells[:, 0] + a[0], cells[:, 1] + a[1], cells[:, 2] + a[2]]
            fb = field[cells[:, 0] + b[0], cells[:, 1] + b[1], cells[:, 2] + b[2]]
            cross = (fa < 0) != (fb < 0)
            t = np.where(cross, fa / np.where(cross, fa - fb, 1.0), 0.0)
            point = np.array(a, float)[None].repeat(len(cells), 0)
            point[:, axis] += t
            total += point * cross[:, None]
            hits += cross
    vertices = (cells + total / hits[:, None]) * step + np.asarray(origin, float)
    faces = []
    for axis in range(3):
        u, v = (axis + 1) % 3, (axis + 2) % 3
        take = [slice(1, -1)] * 3
        take[axis] = slice(0, -1)
        near = inside[tuple(take)]
        shifted = list(take)
        shifted[axis] = slice(1, None)
        far = inside[tuple(shifted)]
        for flip in (False, True):
            edge = (near & ~far) if not flip else (~near & far)
            at = np.argwhere(edge)
            offset = np.ones(3, int)
            offset[axis] = 0
            at = at + offset
            du, dv = np.eye(3, dtype=int)[u], np.eye(3, dtype=int)[v]
            quad = [at, at - du, at - du - dv, at - dv]
            ids = [index[q[:, 0], q[:, 1], q[:, 2]] for q in quad]
            if flip:
                ids = ids[::-1]
            faces += [np.stack([ids[0], ids[1], ids[2]], 1), np.stack([ids[0], ids[2], ids[3]], 1)]
    triangles = np.concatenate(faces)
    return vertices, triangles[(triangles >= 0).all(1)]


def smooth_normals(pos: np.ndarray, tri: np.ndarray) -> np.ndarray:
    face = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    out = np.zeros_like(pos)
    for i in range(3):
        np.add.at(out, tri[:, i], face)
    return unit(out)


def write_glb(target: pathlib.Path, arrays: dict, name: str) -> None:
    """One mesh, one primitive, no material. Winding here is counter-clockwise, as glTF wants."""
    pos = arrays["pos"].astype("<f4")
    chunks = [
        ("POSITION", pos, "VEC3", 5126),
        ("NORMAL", unit(arrays["nor"]).astype("<f4"), "VEC3", 5126),
        ("TEXCOORD_0", arrays["uv"].astype("<f4"), "VEC2", 5126),
        ("COLOR_0", np.clip(arrays["col"], 0, 1).astype("<f4"), "VEC4", 5126),
        ("INDEX", arrays["tri"].reshape(-1).astype("<u4"), "SCALAR", 5125),
    ]
    blob, views, accessors, attributes = b"", [], [], {}
    for key, data, kind, component in chunks:
        raw = data.tobytes()
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw)})
        entry = {"bufferView": len(views) - 1, "componentType": component, "count": len(data), "type": kind}
        if key == "POSITION":
            entry["min"], entry["max"] = pos.min(0).tolist(), pos.max(0).tolist()
        if key != "INDEX":
            attributes[key] = len(accessors)
        accessors.append(entry)
        blob += raw + b"\0" * (-len(raw) % 4)
    document = {
        "asset": {"version": "2.0", "generator": "noctivaga meshkit"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0, "name": name}],
        "meshes": [{"name": name, "primitives": [{"attributes": attributes, "indices": len(accessors) - 1}]}],
        "buffers": [{"byteLength": len(blob)}],
        "bufferViews": views,
        "accessors": accessors,
    }
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    target.parent.mkdir(parents=True, exist_ok=True)
    with open(target, "wb") as out:
        out.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(text) + 8 + len(blob)))
        out.write(struct.pack("<I4s", len(text), b"JSON") + text)
        out.write(struct.pack("<I4s", len(blob), b"BIN\0") + blob)
