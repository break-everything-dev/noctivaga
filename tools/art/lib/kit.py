"""Building blocks for architecture and machines.

Everything is made of chamfered boxes, prisms, lathes and sweeps that share a few
tiling materials (assets/models/props/kit_*.webp), projected in metres. Rooms can
therefore be any size without new textures. Occlusion goes into vertex colours.
"""

from __future__ import annotations

import numpy as np

from . import quat
from .glb import GlbWriter
from .model import catmull, tangents

# material: metres covered by one repeat of its texture
TILE = {"metal": 4.0, "plate": 4.0, "brass": 1.0, "stone": 4.0, "wood": 1.5, "wood_old": 1.5, "floor": 6.0, "cloth": 1.0}
# Materials that wear the textures of another one, darker: whose, and the factor on its colour
TINTED = {"wood_old": ("wood", (.24, .185, .15, 1))}
# Materials without textures: base colour, metallic, roughness, emission, strength
PLAIN = {
    "slit": ((.05, .04, .03, 1), 0, .5, (1.0, .74, .42), 3.0),
    "lamp": ((.05, .05, .05, 1), 0, .4, (1.0, .80, .52), 6.0),
    "current": ((.03, .04, .05, 1), 0, .3, (.50, .78, 1.0), 4.0),
    "ember": ((.03, .01, .005, 1), 0, .8, (1.0, .30, .06), 5.0),
    "glass": ((.05, .065, .07, 1), .2, .05, (0, 0, 0), 1.0),
    "dark": ((.006, .006, .007, 1), 0, .95, (0, 0, 0), 1.0),
    "ivory": ((.42, .38, .30, 1), 0, .45, (0, 0, 0), 1.0),
}


class Kit:
    """Collects triangles per node and material. `at` sets a transform for what follows."""

    def __init__(self, name):
        self.name, self.nodes = name, {"": (None, np.zeros(3))}
        self.node, self._rot, self._pos = "", np.array([0, 0, 0, 1.0]), np.zeros(3)
        self.bins = {}

    def begin(self, node, origin=(0, 0, 0), parent=""):
        """Parts added from now on belong to this node, which turns about `origin`."""
        self.nodes[node] = (parent, np.asarray(origin, float))
        self.node = node
        return self

    def end(self):
        self.node = ""
        return self

    def at(self, pos=(0, 0, 0), rot=None, yaw=0.0):
        self._pos = np.asarray(pos, float)
        self._rot = quat.euler(y=yaw) if rot is None else rot
        return self

    def add(self, verts, faces, normals, material, uv=None):
        """uv: None projects along the main axis of each face, in the part's own space."""
        verts, normals, faces = np.asarray(verts, float), np.asarray(normals, float), np.asarray(faces)
        if uv is None:
            tri = verts[faces]
            fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
            axis = np.abs(fn).argmax(1)
            corner_uv = np.where((axis == 0)[:, None, None], tri[:, :, [2, 1]], np.where((axis == 1)[:, None, None], tri[:, :, [0, 2]], tri[:, :, [0, 1]]))
            # A stable shift per object keeps repeats from lining up.
            corner_uv = corner_uv + np.array([self._pos[0] * .37 + self._pos[2] * .73, self._pos[1] * .51])
            index = faces.reshape(-1)
            verts, normals, uv = verts[index], normals[index], corner_uv.reshape(-1, 2)
            faces = np.arange(len(index)).reshape(-1, 3)
        uv = np.asarray(uv, float) * (1, -1) / TILE.get(material, 1.0)
        v = quat.rotate(self._rot, verts) + self._pos
        n = quat.normalize(quat.rotate(self._rot, normals))
        self.bins.setdefault((self.node, material), []).append((v, n, uv, faces))
        return self

    # -- solids -----------------------------------------------------------
    def box(self, lo, hi, material="metal", bevel=0.02, skip=""):
        """Chamfered box. skip: any of xXyYzZ, faces to leave out (lower case is the low side)."""
        lo, hi = np.asarray(lo, float), np.asarray(hi, float)
        lo, hi = np.minimum(lo, hi), np.maximum(lo, hi)
        b = min(bevel, .45 * float((hi - lo).min()))
        verts, normals, index = [], [], {}
        for cx in (0, 1):
            for cy in (0, 1):
                for cz in (0, 1):
                    c = (cx, cy, cz)
                    corner = np.where(c, hi, lo)
                    inward = np.where(c, -b, b)
                    for a in range(3):
                        p = corner + inward
                        p[a] = corner[a]
                        n = np.zeros(3)
                        n[a] = 1 if c[a] else -1
                        index[c, a] = len(verts)
                        verts.append(p)
                        normals.append(n)
        quads = []
        for a in range(3):
            u, v = [k for k in range(3) if k != a]
            for side in (0, 1):
                if "xyz"[a] in skip and not side or "XYZ"[a] in skip and side:
                    continue
                ring = []
                for q, w in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    c = [0, 0, 0]
                    c[a], c[u], c[v] = side, q, w
                    ring.append(index[tuple(c), a])
                quads.append(ring)
        for a in range(3):
            u, v = [k for k in range(3) if k != a]
            for su in (0, 1):
                for sv in (0, 1):
                    ends = []
                    for along in (0, 1):
                        c = [0, 0, 0]
                        c[a], c[u], c[v] = along, su, sv
                        ends.append((index[tuple(c), u], index[tuple(c), v]))
                    quads.append([ends[0][0], ends[1][0], ends[1][1], ends[0][1]])
        verts, normals = np.array(verts), np.array(normals)
        faces = [t for q in quads for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3]))]
        faces += [tuple(index[c, a] for a in range(3)) for c in {k[0] for k in index}]
        faces = _outward(verts, np.array(faces), normals)
        return self.add(verts, faces, normals, material)

    def prism(self, outline, depth, material="metal", bevel=0.02, frame=None, caps=True):
        """Extrude a convex or gently concave outline [(x, y)] by depth along +Z, with chamfered rims.

        frame: (origin, rotation) to place it.
        """
        p = np.asarray(outline, float)
        area = .5 * np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1])
        if area < 0:
            p = p[::-1]
        m = len(p)
        edge = np.roll(p, -1, 0) - p
        out = quat.normalize(np.stack([edge[:, 1], -edge[:, 0]], 1))
        before = np.roll(out, 1, 0)
        miter = quat.normalize(out + before)
        miter = miter / np.maximum(np.sum(miter * out, 1, keepdims=True), .3)
        inner = p - miter * bevel
        rows = [(inner, 0.0), (p, bevel), (p, depth - bevel), (inner, depth)]
        verts, normals, faces = [], [], []
        for k in range(m):
            j = (k + 1) % m
            n = np.array([*out[k], 0])
            side = [(rows[1], n), (rows[2], n), (rows[0], np.array([0, 0, -1.0])), (rows[3], np.array([0, 0, 1.0]))]
            base = len(verts)
            for (ring, z), normal in side:
                for q in (k, j):
                    verts.append((*ring[q], z))
                    normals.append(normal)
            faces += [(base, base + 1, base + 3), (base, base + 3, base + 2), (base + 4, base + 5, base + 1), (base + 4, base + 1, base),
                      (base + 2, base + 3, base + 7), (base + 2, base + 7, base + 6)]
        if caps:
            from mathutils.geometry import tessellate_polygon

            tris = tessellate_polygon([[(*q, 0.0) for q in inner]])
            for z, normal in ((0.0, (0, 0, -1.0)), (depth, (0, 0, 1.0))):
                base = len(verts)
                verts += [(*q, z) for q in inner]
                normals += [normal] * m
                faces += [tuple(base + i for i in t) for t in tris]
        verts, normals = np.array(verts, float), np.array(normals, float)
        faces = _outward(verts, np.array(faces), normals)
        if frame is not None:
            origin, rot = frame
            verts, normals = quat.rotate(rot, verts) + origin, quat.rotate(rot, normals)
        return self.add(verts, faces, normals, material)

    def lathe(self, profile, material="brass", sides=24, origin=(0, 0, 0), axis=(0, 1, 0), sharp=32.0, facet=False, arc=360.0):
        """Turn [(radius, along)] about an axis through origin. Corners over `sharp` degrees stay crisp."""
        prof = np.asarray(profile, float)
        keep = np.concatenate([[True], np.linalg.norm(np.diff(prof, axis=0), axis=1) > 1e-7])
        prof = prof[keep]
        seg = np.diff(prof, axis=0)
        slope = quat.normalize(np.stack([seg[:, 1], -seg[:, 0]], 1))
        a = np.radians(np.linspace(0, arc, sides + 1))
        turn = quat.between(np.array([0, 1.0, 0]), np.asarray(axis, float))
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(seg, axis=1))])
        verts, normals, faces, uv = [], [], [], []
        for k in range(len(seg)):
            n0 = n1 = slope[k]
            if k and np.degrees(np.arccos(np.clip(slope[k] @ slope[k - 1], -1, 1))) < sharp:
                n0 = quat.normalize(slope[k] + slope[k - 1])
            if k < len(seg) - 1 and np.degrees(np.arccos(np.clip(slope[k] @ slope[k + 1], -1, 1))) < sharp:
                n1 = quat.normalize(slope[k] + slope[k + 1])
            wide = max(prof[k, 0], prof[k + 1, 0])
            for j in range(sides):
                base = len(verts)
                for q, n in ((k, n0), (k + 1, n1)):
                    for i in (j, j + 1):
                        c, s = np.cos(a[i]), np.sin(a[i])
                        verts.append((prof[q, 0] * c, prof[q, 1], prof[q, 0] * s))
                        w = a[j] * .5 + a[j + 1] * .5 if facet else a[i]
                        normals.append((n[0] * np.cos(w), n[1], n[0] * np.sin(w)))
                        uv.append((a[i] * wide, run[q]))
                faces += [(base, base + 2, base + 3), (base, base + 3, base + 1)]
        verts, normals, faces = np.array(verts), np.array(normals), np.array(faces)
        tri = verts[faces]
        good = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) > 1e-10
        faces = _outward(verts, faces[good], normals)
        return self.add(quat.rotate(turn, verts) + origin, faces, quat.rotate(turn, normals), material, uv)

    def sweep(self, section, path, material="metal", up=(0, 1, 0), smooth=0, closed=False, caps=True, scale=None):
        """Carry an outline [(across, up)] along a path. Flat-sided unless the path itself curves."""
        path = np.asarray(path, float)
        if smooth:
            path = catmull(path, smooth)
        sec = np.asarray(section, float)
        if .5 * np.sum(sec[:, 0] * np.roll(sec[:, 1], -1) - np.roll(sec[:, 0], -1) * sec[:, 1]) < 0:
            sec = sec[::-1]
        m, k = len(path), len(sec)
        t = np.gradient(path, axis=0) if not closed else np.roll(path, -1, 0) - np.roll(path, 1, 0)
        t = quat.normalize(t)
        x = quat.normalize(quat.cross(np.broadcast_to(np.asarray(up, float), t.shape), t))
        y = quat.cross(t, x)
        size = np.ones(m) if scale is None else np.asarray(scale, float)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        edge = np.roll(sec, -1, 0) - sec
        out = quat.normalize(np.stack([edge[:, 1], -edge[:, 0]], 1))
        around = np.concatenate([[0], np.cumsum(np.linalg.norm(edge, axis=1))])
        verts, normals, faces, uv = [], [], [], []
        for j in range(k):
            base = len(verts)
            for i in range(m):
                for q, r in ((j, around[j]), ((j + 1) % k, around[j + 1])):
                    verts.append(path[i] + (x[i] * sec[q, 0] + y[i] * sec[q, 1]) * size[i])
                    normals.append(x[i] * out[j, 0] + y[i] * out[j, 1])
                    uv.append((r, run[i]))
            count = m if closed else m - 1
            for i in range(count):
                a, b = base + 2 * i, base + 2 * ((i + 1) % m)
                faces += [(a, a + 1, b + 1), (a, b + 1, b)]
        if caps and not closed:
            from mathutils.geometry import tessellate_polygon

            tris = tessellate_polygon([[(*q, 0.0) for q in sec]])
            for i, sign in ((0, -1), (m - 1, 1)):
                base = len(verts)
                verts += [path[i] + (x[i] * q[0] + y[i] * q[1]) * size[i] for q in sec]
                normals += [t[i] * sign] * k
                uv += [tuple(q) for q in sec]
                faces += [tuple(base + c for c in tri) for tri in tris]
        verts, normals = np.array(verts), np.array(normals)
        return self.add(verts, _outward(verts, np.array(faces), normals), normals, material, np.array(uv))

    def quad(self, corners, material="slit"):
        """One flat panel; corners run counter-clockwise seen from its front."""
        c = np.asarray(corners, float)
        n = quat.normalize(np.cross(c[1] - c[0], c[2] - c[0]))
        return self.add(c, [(0, 1, 2), (0, 2, 3)], [n] * 4, material)

    def bolts(self, points, normal, radius=.03, material="brass", sides=6):
        for p in points:
            self.lathe([(radius, 0), (radius, radius * .5), (radius * .7, radius * .9), (.0005, radius)], material, sides, origin=p, axis=normal, facet=True)
        return self

    # -- output -----------------------------------------------------------
    def merged(self):
        """{(node, material): (verts, normals, uv, faces)}"""
        out = {}
        for key, chunks in self.bins.items():
            base, parts = 0, [[], [], [], []]
            for v, n, uv, f in chunks:
                for store, value in zip(parts, (v, n, uv, f + base)):
                    store.append(value)
                base += len(v)
            out[key] = tuple(np.vstack(p) for p in parts)
        return out

    def export(self, folder, occlusion=True, reach=1.5, samples=16, collision=False):
        """Write <folder>/<name>.glb. Nodes ending in -col get collision shapes from Godot's importer."""
        groups = self.merged()
        shade = _vertex_occlusion(groups, reach, samples) if occlusion else {}
        out, made, index = GlbWriter(), {}, {None: None}
        order = [n for n in self.nodes]
        for node in order:
            parent, origin = self.nodes[node]
            above = np.zeros(3) if parent is None else self.nodes[parent][1]
            prims = []
            for (owner, material), (v, n, uv, f) in groups.items():
                if owner != node:
                    continue
                t = tangents(v, n, uv, f)
                attributes = {"POSITION": out.array((v - origin).astype(np.float32), 34962, True), "NORMAL": out.array(n.astype(np.float32), 34962),
                              "TANGENT": out.array(t.astype(np.float32), 34962), "TEXCOORD_0": out.array(uv.astype(np.float32), 34962)}
                if (owner, material) in shade and material not in PLAIN:
                    attributes["COLOR_0"] = out.array(shade[owner, material], 34962, normalized=True)
                if material not in made:
                    made[material] = _material(out, material)
                prims.append({"attributes": attributes, "material": made[material], "indices": out.array(f.astype(np.uint32).ravel(), 34963)})
            fields = {"mesh": out.add("meshes", {"name": node or self.name, "primitives": prims})} if prims else {}
            if node:
                index[node] = out.node(node, index[parent], translation=(origin - above).tolist(), **fields)
            else:
                index[node] = out.node(self.name, None, **fields)
        out.save(folder / f"{self.name}.glb")
        return sum(len(f) for _, _, _, f in groups.values())


def _material(out, name):
    if name in PLAIN:
        color, metallic, rough, glow, strength = PLAIN[name]
        return out.material(f"kit_{name}", color=color, metallic=metallic, roughness=rough, emissive=glow, strength=strength)
    base, color = TINTED.get(name, (name, (1, 1, 1, 1)))
    return out.material(f"kit_{name}", {slot: f"kit_{base}_{slot}.webp" for slot in ("albedo", "normal", "orm")}, color=color)


def _outward(verts, faces, normals):
    """Wind triangles to agree with their normals."""
    tri = verts[faces]
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    wrong = np.sum(fn * normals[faces].mean(1), 1) < 0
    return np.where(wrong[:, None], faces[:, ::-1], faces)


def _vertex_occlusion(groups, reach, samples):
    """Ambient occlusion per vertex as RGBA bytes, by ray casting."""
    from mathutils.bvhtree import BVHTree

    keys = list(groups)
    verts = np.vstack([groups[k][0] for k in keys])
    normals = np.vstack([groups[k][1] for k in keys])
    base, faces = 0, []
    for k in keys:
        faces.append(groups[k][3] + base)
        base += len(groups[k][0])
    tree = BVHTree.FromPolygons(verts.tolist(), np.vstack(faces).tolist())
    # Vertices that sit at the same place with the same normal share their rays.
    tag = np.round(np.concatenate([verts * 200, normals * 8], 1)).astype(np.int64)
    _, first, inverse = np.unique(tag, axis=0, return_index=True, return_inverse=True)
    k = np.arange(samples) + .5
    phi, z = np.pi * (1 + 5**.5) * k, np.sqrt(1 - k / samples)
    local = np.stack([np.sqrt(1 - z * z) * np.cos(phi), np.sqrt(1 - z * z) * np.sin(phi), z], 1)
    value = np.empty(len(first), np.float32)
    for row, i in enumerate(first):
        n = normals[i]
        x = quat.normalize(np.cross(n, (.31, .9, .29)))
        rays = local[:, :1] * x + local[:, 1:2] * np.cross(n, x) + local[:, 2:] * n
        start = verts[i] + n * .004
        blocked = 0.0
        for d in rays:
            hit = tree.ray_cast(start.tolist(), d.tolist(), reach)[3]
            if hit is not None:
                blocked += 1 - hit / reach
        value[row] = 1 - blocked / samples
    value = np.clip(.25 + .75 * value, 0, 1) ** 1.2
    shade = (value[inverse.ravel()] * 255).astype(np.uint8)
    out, start = {}, 0
    for key in keys:
        n = len(groups[key][0])
        g = shade[start:start + n]
        out[key] = np.stack([g, g, g, np.full(n, 255, np.uint8)], 1)
        start += n
    return out
