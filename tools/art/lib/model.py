"""Parts, skin weights, UV packing and glTF export for one skinned or static model."""

from __future__ import annotations

import re
from dataclasses import dataclass, field

import numpy as np

from . import quat
from .sdf import catmull


@dataclass
class Part:
    """One surface. Triangles, with optional per-vertex UV in metres and paint coordinates."""

    name: str
    verts: np.ndarray
    faces: np.ndarray
    paint: str                          # which surface shader paints it
    uv: np.ndarray | None = None        # None: unwrap automatically
    st: np.ndarray | None = None        # free per-vertex coordinates for the shader
    form: object = None                 # Sculpt to take exact normals from
    bones: dict | str | None = None     # rigid bone, {bone: weight}, or None for automatic
    weights: np.ndarray | None = None   # (N, bones) dense, overrides `bones`
    normals: np.ndarray | None = None
    density: float = 1.0                # texel density multiplier
    mirror_of: int | None = None        # shares the UVs of an earlier part
    material: str = "main"
    node: str = ""                      # parts with a name here become a mesh of their own, <model>_<node>
    data: dict = field(default_factory=dict)


# -- building surfaces ----------------------------------------------------

def grid_faces(nu, nv, closed=False):
    """Quads of an nu x nv vertex grid as triangles; u is the first index."""
    i = np.arange(nu if closed else nu - 1)[:, None]
    j = np.arange(nv - 1)[None]
    a = (i * nv + j).ravel()
    b = (((i + 1) % nu) * nv + j).ravel()
    return np.concatenate([np.stack([a, b, b + 1], 1), np.stack([a, b + 1, a + 1], 1)])


def smooth_normals(verts, faces, weld=1e-5):
    """Angle-weighted normals, shared between coincident vertices."""
    tri = verts[faces]
    e = [quat.normalize(tri[:, (k + 1) % 3] - tri[:, k]) for k in range(3)]
    fn = quat.normalize(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]))
    _, group = np.unique(np.round(verts / weld).astype(np.int64), axis=0, return_inverse=True)
    group = group.ravel()
    total = np.zeros((group.max() + 1, 3))
    for k in range(3):
        angle = np.arccos(np.clip(-np.sum(e[k] * e[(k + 2) % 3], 1), -1, 1))
        np.add.at(total, group[faces[:, k]], fn * angle[:, None])
    return quat.normalize(total)[group]


# How strongly a surface catches a light from behind (src/core/look/rim.gdshader reads it from UV2).
_RIM = {"hair": 1.0, "skin": .60, "mouth": 0.0, "eye": 0.0}
_RIM_ELSE = .45


def plate(name, surface, s_range, t_range, nu, nv, thickness=0.006, lip=0.016, paint="steel",
          bones=None, edge=0.004, trim=None, closed=False, creases=(), creases_t=(), **kwargs):
    """A sheet of armour or cloth over a parametric surface.

    surface(s, t) -> points (arrays in, (…,3) out). s runs around, t along. The
    sheet gets a rounded rim and a short returned lip, not a full inner face.
    trim(u, v) may reshape the outline: it receives 0..1 grids and returns them.
    creases, creases_t: values of s and t where the surface folds; they get tight support loops.
    Paint coordinates `st` are metres from the left and bottom edge, then width
    and length, so shaders can place beads, rivets and seams.
    """
    ease = lambda n: np.concatenate([[0, 0.035], np.linspace(0.09, 0.91, n - 4), [0.965, 1]])
    if closed:
        nu += 1  # the seam column is doubled so that the UVs can run right round
    u = np.linspace(0, 1, nu) if closed else ease(nu)
    u = _support(u, creases, s_range, 0.09 / nu, 0.35 / nu)
    nu = len(u)
    v = _support(ease(nv), creases_t, t_range, 0.09 / nv, 0.35 / nv)
    nv = len(v)
    uu, vv = np.meshgrid(u, v, indexing="ij")
    if trim is not None:
        uu, vv = trim(uu, vv)
    s = s_range[0] + (s_range[1] - s_range[0]) * uu
    t = t_range[0] + (t_range[1] - t_range[0]) * vv
    p = surface(s, t)
    eps_s, eps_t = 1e-3 * np.ptp(s_range), 1e-3 * np.ptp(t_range)
    ds = surface(s + eps_s, t) - surface(s - eps_s, t)
    dt = surface(s, t + eps_t) - surface(s, t - eps_t)
    n = quat.normalize(np.cross(ds, dt))
    face = grid_faces(nu, nv)
    # Point the normals outwards, away from the sheet's inner side.
    inward = kwargs.pop("inside", None)
    if inward is not None:
        if np.mean(np.sum(n * (p - np.asarray(inward)), -1)) < 0:
            n = -n
    tri = p.reshape(-1, 3)[face]
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    if np.mean(np.sum(fn * n.reshape(-1, 3)[face[:, 0]], 1)) < 0:
        face = face[:, ::-1]
    width = np.linalg.norm(np.diff(p, axis=0), axis=-1)
    length = np.linalg.norm(np.diff(p, axis=1), axis=-1)
    along_s = np.concatenate([np.zeros((1, nv)), np.cumsum(width, 0)])
    along_t = np.concatenate([np.zeros((nu, 1)), np.cumsum(length, 1)], 1)
    total_s, total_t = np.broadcast_to(width.sum(0), p.shape[:2]), np.broadcast_to(length.sum(1)[:, None], p.shape[:2])
    st = np.stack([along_s, along_t, total_s, total_t], -1)
    outer = p + n * thickness
    verts, uv, stv, normals = [outer.reshape(-1, 3)], [st[..., :2].reshape(-1, 2)], [st.reshape(-1, 4)], [n.reshape(-1, 3)]
    faces = [face]
    # Rim loop order: counter-clockwise in grid space.
    if closed:
        loops = [np.arange(nu - 1) * nv, (np.arange(nu - 1) * nv + nv - 1)[::-1]]
    else:
        loops = [np.concatenate([np.arange(nu) * nv, (nu - 1) * nv + np.arange(1, nv),
                                 (np.arange(nu - 2, -1, -1)) * nv + nv - 1, np.arange(nv - 2, 0, -1)])]
    flat_p, flat_n = p.reshape(-1, 3), n.reshape(-1, 3)
    for loop in loops:
        m = len(loop)
        base = sum(len(x) for x in verts)
        here = flat_p[loop]
        tangent = quat.normalize(np.roll(here, -1, 0) - np.roll(here, 1, 0))
        out = quat.normalize(np.cross(tangent, flat_n[loop]))
        grid_mid = flat_p.reshape(nu, nv, 3)
        middle = grid_mid.mean((0, 1)) if not closed else (
            grid_mid[:, 1].mean(0) if loop[0] % nv == 0 else grid_mid[:, -2].mean(0))
        if np.mean(np.sum(out * (here - middle), 1)) < 0:
            out = -out
        rows = [(outer.reshape(-1, 3)[loop], quat.normalize(flat_n[loop] + 0.6 * out)),
                (here + flat_n[loop] * thickness * 0.45 + out * edge * 0.7, out),
                (here - out * 0.001, quat.normalize(out - 0.8 * flat_n[loop])),
                (here - out * lip - flat_n[loop] * 0.001, -flat_n[loop])]
        offsets = [0.0, thickness * 0.8, thickness * 1.4, thickness * 1.4 + lip]
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(here, axis=0), axis=1))])
        closing = np.linalg.norm(here[0] - here[-1])
        for (row, rn), off in zip(rows, offsets):
            row = np.vstack([row, row[:1]])
            verts.append(row)
            normals.append(np.vstack([rn, rn[:1]]))
            uv.append(np.stack([np.append(run, run[-1] + closing), np.full(m + 1, off)], 1))
            stv.append(np.tile([-1.0, off, 0, 0], (m + 1, 1)))
        ring = grid_faces(4, m + 1)
        tri = np.vstack(verts)[ring + base]
        fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
        rn = np.vstack(normals)[ring + base].mean(1)
        if np.mean(np.sum(fn * rn, 1)) < 0:
            ring = ring[:, ::-1]
        faces.append(ring + base)
    part = Part(name, np.vstack(verts), np.vstack(faces), paint, uv=np.vstack(uv), st=np.vstack(stv),
                bones=bones, normals=np.vstack(normals), **kwargs)
    # Rim strips are separate islands: remember which vertices belong to the face.
    part.data["island"] = np.concatenate([np.zeros(nu * nv, int), np.repeat(
        np.arange(1, len(loops) + 1), [4 * (len(x) + 1) for x in loops])])
    return part


def spikes(name, bases, tips, radii, paint, bend=None, sides=5, rows=3, **kwargs):
    """Many small curved cones in one part: teeth, claws, quills. bend: sideways offset at mid-length."""
    verts, normals, faces, uv, st = [], [], [], [], []
    profile = np.linspace(0, 1, rows + 1)
    for k, (a, b, r) in enumerate(zip(np.asarray(bases, float), np.asarray(tips, float), radii)):
        way = quat.normalize(b - a)
        x = quat.normalize(np.cross(way, (0.3, 0.9, 0.31)))
        z = np.cross(x, way)
        off = np.zeros(3) if bend is None else np.asarray(bend[k], float)
        start = len(verts)
        for t in profile:
            middle = a + (b - a) * t + off * 4 * t * (1 - t)
            size = r * (1 - t) ** .8 + r * .02
            for j in range(sides + 1):
                angle = 2 * np.pi * j / sides
                d = x * np.cos(angle) + z * np.sin(angle)
                verts.append(middle + d * size)
                normals.append(quat.normalize(d + way * r / np.linalg.norm(b - a)))
                uv.append((angle * r, t * np.linalg.norm(b - a)))
                st.append((t, k, r, j / sides))
        faces.append(grid_faces(rows + 1, sides + 1) + start)
    verts, normals, faces = np.array(verts), np.array(normals), np.vstack(faces)
    tri = verts[faces]
    wrong = np.sum(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]) * normals[faces[:, 0]], 1) < 0
    faces[wrong] = faces[wrong][:, ::-1]
    part = Part(name, verts, faces, paint, uv=np.array(uv), st=np.array(st), normals=normals, **kwargs)
    part.data["island"] = np.array(st)[:, 1].astype(int)
    return part


def _support(knots, creases, span, tight, gap):
    for crease in creases:
        c = (crease - span[0]) / (span[1] - span[0])
        knots = knots[(np.abs(knots - c) > gap) | (knots < 1e-6) | (knots > 1 - 1e-6)]
        extra = np.array([c - tight, c, c + tight])
        knots = np.unique(np.concatenate([knots, extra[(extra > 0.004) & (extra < 0.996)]]))
    return knots


class Tube:
    """Elliptical limb surface: point(theta in degrees, t in 0..1) with splined sections.

    theta 0 faces `up`, positive towards cross(direction, up). Profile rows: across, up, down.
    """

    def __init__(self, points, across, front, back=None, up=(0, 0, 1), power=2.0, facets=None):
        self.points = np.asarray(points, float)
        self.prof = np.stack([across, front, front if back is None else back], 1).astype(float)
        self.up, self.power = np.asarray(up, float), power
        # facets: angles where the section is folded; between them it runs straight.
        self.facets = None if facets is None else np.unique(np.asarray(facets, float) % 360)
        fine = catmull(self.points, 160)
        self._t = np.linspace(0, 1, len(fine))
        self._pts = fine
        self._prof = catmull(self.prof, 160)
        self._t2 = np.linspace(0, 1, len(self._prof))

    def frame(self, t):
        t = np.asarray(t, float)
        p = np.stack([np.interp(t, self._t, self._pts[:, a]) for a in range(3)], -1)
        # Continue straight past both ends so that plates may overhang.
        a = self._pts[1] - self._pts[0], self._pts[-1] - self._pts[-2]
        step = self._t[1]
        p = p + np.minimum(t, 0)[..., None] / step * a[0] + np.maximum(t - 1, 0)[..., None] / step * a[1]
        d = np.stack([np.interp(t + 0.02, self._t, self._pts[:, a]) - np.interp(t - 0.02, self._t, self._pts[:, a])
                      for a in range(3)], -1)
        y = quat.normalize(d)
        x = quat.normalize(np.cross(y, np.broadcast_to(self.up, y.shape)))
        return p, x, y, np.cross(x, y)

    def radii(self, t):
        return np.stack([np.interp(t, self._t2, self._prof[:, a]) for a in range(3)], -1)

    def __call__(self, theta, t, lift=0.0):
        p, x, _, z = self.frame(t)
        r = self.radii(t) + np.asarray(lift, float)[..., None] if np.ndim(lift) else self.radii(t) + lift
        if self.facets is None:
            u, v = self._section(np.radians(theta), r)
        else:
            theta = np.asarray(theta, float) % 360
            ring = np.concatenate([self.facets, [self.facets[0] + 360]])
            theta = np.where(theta < ring[0], theta + 360, theta)
            i = np.clip(np.searchsorted(ring, theta, "right") - 1, 0, len(ring) - 2)
            u0, v0 = self._section(np.radians(ring[i]), r)
            u1, v1 = self._section(np.radians(ring[i + 1]), r)
            ds, dc = np.sin(np.radians(theta)), np.cos(np.radians(theta))
            # Where the ray at theta meets the chord between the two folds.
            reach = (u0 * v1 - v0 * u1) / (ds * (v1 - v0) - dc * (u1 - u0))
            u, v = ds * reach, dc * reach
        return p + x * u[..., None] + z * v[..., None]

    def _section(self, a, r):
        c, s = np.cos(a), np.sin(a)
        rv = np.where(c > 0, r[..., 1], r[..., 2])
        k = (np.abs(c) ** self.power + np.abs(s) ** self.power) ** (-1 / self.power)
        return r[..., 0] * s * k, rv * c * k

    def folds(self, low, high):
        """Facet angles inside a range, for plate(creases=...)."""
        out = [f + turn for f in self.facets for turn in (-360, 0, 360)]
        return tuple(sorted(f for f in out if low + 1 < f < high - 1))


# -- skinning -------------------------------------------------------------

def bone_segments(skel, tips=None):
    """Head and tail of every bone at rest; leaf tails come from `tips` or a guess."""
    rot, pos = skel.rest_global()
    tails = pos.copy()
    for i in range(len(pos)):
        kids = [j for j, p in enumerate(skel.parents) if p == i]
        if kids:
            tails[i] = pos[kids].mean(0) if len(kids) > 1 else pos[kids[0]]
        else:
            tails[i] = pos[i] + quat.rotate(rot[i], np.array([0, 0.04, 0]))
    for name, tail in (tips or {}).items():
        tails[skel.index[name]] = tail
    return pos, tails


def auto_weights(verts, faces, skel, radii, tips=None, power=5.0, smooth=6):
    """Weights from distance to bone capsules, limited to the nearest bone's family, then relaxed.

    radii: {bone: radius}; only the bones listed take part.
    """
    head, tail = bone_segments(skel, tips)
    names = [n for n in skel.names if n in radii]
    ids = [skel.index[n] for n in names]
    dist = np.empty((len(verts), len(names)))
    for k, i in enumerate(ids):
        ab = tail[i] - head[i]
        h = np.clip((verts - head[i]) @ ab / max(ab @ ab, 1e-9), 0, 1)
        dist[:, k] = np.linalg.norm(verts - head[i] - h[:, None] * ab, axis=1) / radii[names[k]]
    nearest = dist.argmin(1)
    linked = np.eye(len(names), dtype=bool)
    slot = {i: k for k, i in enumerate(ids)}
    for k, i in enumerate(ids):
        p = skel.parents[i]
        while p >= 0 and p not in slot:
            p = skel.parents[p]
        if p >= 0:
            linked[k, slot[p]] = linked[slot[p], k] = True
    w = 1 / np.maximum(dist, 0.05) ** power * linked[nearest]
    w /= w.sum(1, keepdims=True)
    w = relax(w, verts, faces, smooth)
    dense = np.zeros((len(verts), len(skel.names)))
    dense[:, ids] = w
    return dense


def borrow_weights(verts, faces, body, smooth=4, near=6):
    """Weights for cloth: those of the skin beneath it, so that a sleeve goes where its arm goes.

    body: (verts, weights) of the whole body, hidden parts included.
    """
    from scipy.spatial import cKDTree

    far, which = cKDTree(body[0]).query(verts, near)
    share = 1 / np.maximum(far, 1e-4) ** 2
    w = np.einsum("ij,ijk->ik", share, body[1][which]) / share.sum(1, keepdims=True)
    return relax(w, verts, faces, smooth)


def relax(values, verts, faces, times, amount=0.6):
    """Laplacian smoothing of per-vertex values over the surface."""
    from scipy.sparse import coo_matrix, diags

    e = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    n = len(verts)
    link = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)).tocsr()
    link = ((link + link.T) > 0).astype(float)
    step = diags(1 / np.maximum(np.asarray(link.sum(1)).ravel(), 1)) @ link
    for _ in range(times):
        values = values * (1 - amount) + (step @ values) * amount
    return values


def dense(weights, skel):
    """The same weights with a column for bones that were added since."""
    return np.pad(weights, ((0, 0), (0, len(skel.names) - weights.shape[1])))


def dense_weights(part, skel):
    """A part's (vertices, bones) weights; bones added after the part was made read 0."""
    if part.weights is not None:
        return dense(part.weights, skel)
    w = np.zeros((len(part.verts), len(skel.names)))
    bones = {part.bones: 1.0} if isinstance(part.bones, str) else part.bones
    for bone, value in bones.items():
        w[:, skel.index[bone]] = value
    return w


def top4(dense):
    """Dense weights to four joints and normalised weights."""
    order = np.argsort(-dense, 1)[:, :4]
    w = np.take_along_axis(dense, order, 1)
    w[w < 0.004] = 0
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    order[w == 0] = 0
    return order.astype(np.uint16), w.astype(np.float32)


# -- assembling -----------------------------------------------------------

def other_side(name):
    """Swap the side in thigh_l, index_01_l and cloak_skirt_l2_1 alike."""
    if re.search(r"_[lr]$", name):
        return name[:-1] + ("r" if name[-1] == "l" else "l")
    return re.sub(r"_([lr])(\d+_\d+)$", lambda m: ("_r" if m[1] == "l" else "_l") + m[2], name)


class Model:
    """A list of parts, merged once and shared by the painter, previews and exporter."""

    def __init__(self, name, skel=None):
        self.name, self.skel, self.parts = name, skel, []

    def add(self, part):
        self.parts.append(part)
        return part

    def add_mirrored(self, part, rename=None):
        """Append the reflection in X, sharing texture space, with _l and _r bones swapped."""
        flip = np.array([-1, 1, 1.0])
        source = next(i for i, p in enumerate(self.parts) if p is part)
        swap = other_side
        bones = part.bones
        if isinstance(bones, str):
            bones = swap(bones)
        elif isinstance(bones, dict):
            bones = {swap(k): v for k, v in bones.items()}
        weights = None
        if part.weights is not None:
            order = [self.skel.index.get(swap(n), i) for i, n in enumerate(self.skel.names)]
            weights = part.weights[:, order]
        twin = Part(rename or swap(part.name), part.verts * flip, part.faces[:, ::-1], part.paint,
                    uv=part.uv, st=part.st, bones=bones, weights=weights,
                    normals=None if part.normals is None else part.normals * flip,
                    mirror_of=source, material=part.material, node=part.node, data=part.data)
        return self.add(twin)

    def finish(self, margin=0.0018, scale_uv=True, shape="CONCAVE"):
        """Weld everything into flat arrays and lay out the texture atlas."""
        from . import unwrap

        for part in self.parts:
            if part.normals is None:
                part.normals = part.form.gradient(part.verts) if part.form is not None else smooth_normals(part.verts, part.faces)
            part.normals = np.asarray(part.normals, float)
        unwrap.pack(self.parts, margin, scale_uv, shape)
        chunks = {k: [] for k in ("v", "n", "uv", "st", "part", "joint", "weight")}
        faces, tri_part, base = [], [], 0
        for index, part in enumerate(self.parts):
            source, f, uv = part.data["split"]
            chunks["v"].append(part.verts[source])
            chunks["n"].append(part.normals[source])
            chunks["uv"].append(uv)
            st = np.zeros((len(part.verts), 4)) if part.st is None else np.pad(
                np.asarray(part.st, float), ((0, 0), (0, 4 - np.shape(part.st)[1])))
            chunks["st"].append(st[source])
            chunks["part"].append(np.full(len(source), index))
            if self.skel is not None:
                j, w = top4(dense_weights(part, self.skel))
                chunks["joint"].append(j[source])
                chunks["weight"].append(w[source])
            faces.append(f + base)
            tri_part.append(np.full(len(f), index))
            base += len(source)
        self.v, self.n = np.vstack(chunks["v"]), np.vstack(chunks["n"])
        self.uv, self.st = np.vstack(chunks["uv"]), np.vstack(chunks["st"])
        self.vertex_part = np.concatenate(chunks["part"])
        self.f, self.tri_part = np.vstack(faces), np.concatenate(tri_part)
        if self.skel is not None:
            self.joint, self.weight = np.vstack(chunks["joint"]), np.vstack(chunks["weight"])
        self.t = tangents(self.v, self.n, self.uv, self.f)
        return self

    def warp(self, shape):
        """Re-proportion the finished model and its skeleton with a smooth map of space."""
        e = 1e-4
        columns = [(shape(self.v + np.eye(3)[a] * e) - shape(self.v - np.eye(3)[a] * e)) / (2 * e) for a in range(3)]
        jacobian = np.stack(columns, -1)
        self.n = quat.normalize(np.einsum("ijk,ij->ik", np.linalg.inv(jacobian), self.n))
        self.v = shape(self.v)
        self.t = tangents(self.v, self.n, self.uv, self.f)
        if self.skel is not None:
            rot, pos = self.skel.rest_global()
            # The root stays at the origin wherever the map would take it; all others go with the mesh.
            pos = np.where((np.asarray(self.skel.parents) < 0)[:, None], pos, shape(pos))
            for i, p in enumerate(self.skel.parents):
                if p >= 0:
                    self.skel.rest_t[i] = quat.rotate(quat.inv(rot[p]), pos[i] - pos[p])

    def primitives(self, out, chosen, materials, made, skin=None, origin=(0, 0, 0)):
        """glTF primitives, one per material, of the triangles where `chosen` (per part) is true."""
        prims = []
        rim = np.zeros(len(self.v), np.float32)
        rim[self.f] = np.array([_RIM.get(p.paint, _RIM_ELSE) for p in self.parts], np.float32)[self.tri_part][:, None]
        for name, options in materials.items():
            which = np.array([p.material == name for p in self.parts]) & chosen
            tri = self.f[which[self.tri_part]]
            if not len(tri):
                continue
            used, tri = np.unique(tri, return_inverse=True)
            attributes = {
                "POSITION": out.array((self.v[used] - np.asarray(origin)).astype(np.float32), 34962, True),
                "NORMAL": out.array(self.n[used].astype(np.float32), 34962),
                "TANGENT": out.array(self.t[used].astype(np.float32), 34962),
                "TEXCOORD_0": out.array(self.uv[used].astype(np.float32), 34962),
            }
            if skin is not None:
                attributes["TEXCOORD_1"] = out.array(np.stack([rim[used], 0 * rim[used]], 1), 34962)
                attributes["JOINTS_0"] = out.array(self.joint[used], 34962)
                attributes["WEIGHTS_0"] = out.array(self.weight[used], 34962)
            if name not in made:
                made[name] = out.material(f"{self.name}_{name}", **options)
            prims.append({"attributes": attributes, "material": made[name],
                          "indices": out.array(tri.astype(np.uint32).ravel(), 34963)})
        return prims

    def export_nodes(self, path, materials, nodes, owner):
        """A static model as a tree. nodes: {name: (parent, origin)}; owner: node name per part."""
        from .glb import GlbWriter

        out, made = GlbWriter(), {}
        index = {None: out.node(self.name)}
        origins = {None: np.zeros(3)}
        for name, (parent, origin) in nodes.items():
            origins[name] = np.asarray(origin, float)
            prims = self.primitives(out, np.array([o == name for o in owner]), materials, made, origin=origin)
            fields = {"mesh": out.add("meshes", {"name": name, "primitives": prims})} if prims else {}
            index[name] = out.node(name, index[parent], translation=(origins[name] - origins[parent]).tolist(), **fields)
        out.save(path)

    def export(self, path, materials, clips=None):
        """materials: {name: kwargs for GlbWriter.material}. clips: {name: Clip}."""
        from .glb import GlbWriter

        out = GlbWriter()
        # The model is a child of a plain root so that scenes can offset it.
        top = out.node(self.name)
        skin = None
        if self.skel is not None:
            skin, joints = write_skin(out, self.skel, top)
        made = {}
        for node in sorted({p.node for p in self.parts}):
            chosen = np.array([p.node == node for p in self.parts])
            mesh = out.add("meshes", {"name": node or self.name, "primitives": self.primitives(out, chosen, materials, made, skin)})
            fields = {"mesh": mesh} if skin is None else {"mesh": mesh, "skin": skin}
            out.node(f"{self.name}_{node or 'mesh'}", top, **fields)
        for name, clip in (clips or {}).items():
            write_clip(out, name, clip, joints)
        out.save(path)


def write_skin(out, skel, parent):
    joints = []
    for i, name in enumerate(skel.names):
        p = parent if skel.parents[i] < 0 else joints[skel.parents[i]]
        joints.append(out.node(name, p, translation=skel.rest_t[i].tolist(), rotation=skel.rest_q[i].tolist()))
    rot, pos = skel.rest_global()
    inverse = np.linalg.inv(skel.matrices(rot, pos))
    bind = out.array(np.swapaxes(inverse, 1, 2).reshape(-1, 16).astype(np.float32))
    return out.add("skins", {"joints": joints, "inverseBindMatrices": bind, "skeleton": joints[0]}), joints


# Bones that only the game moves; clips leave them alone.
_GAME_ONLY = re.compile(r"(eye|lidlow|mouth|cheek|brow)_[lr]|jaw")


def write_clip(out, name, clip, joints):
    """Loops get a closing key and the -loop suffix that Godot's importer looks for."""
    q, t = clip.q, clip.t
    if clip.loop:
        q, t = np.concatenate([q, q[:1]]), np.concatenate([t, t[:1]])
    q = quat.smooth_sign(q).astype(np.float32)
    times = out.array(np.arange(len(q), dtype=np.float32) / 30, bounds=True)
    ends = out.array(np.array([0, (len(q) - 1) / 30], np.float32), bounds=True)
    channels, samplers = [], []
    for i in range(len(joints)):
        if _GAME_ONLY.fullmatch(clip.skel.names[i]):
            continue
        rest = clip.skel.rest_t[i]
        for path, data, still in (("rotation", q[:, i], None), ("translation", t[:, i], rest)):
            if still is not None and np.abs(data - still).max() < 1e-5:
                continue
            fixed = np.abs(data - data[0]).max() < 1e-5
            values = data[[0, 0]] if fixed else data
            samplers.append({"input": ends if fixed else times, "interpolation": "LINEAR",
                             "output": out.array(values.astype(np.float32))})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": joints[i], "path": path}})
    out.add("animations", {"name": name + ("-loop" if clip.loop else ""), "channels": channels, "samplers": samplers})


def tangents(v, n, uv, f):
    """Per-vertex tangents; w is the handedness so that bitangent = cross(n, t) * w points up the image."""
    a, b, c = (v[f[:, k]] for k in range(3))
    ua, ub, uc = (uv[f[:, k]] for k in range(3))
    e1, e2, d1, d2 = b - a, c - a, ub - ua, uc - ua
    det = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]
    safe = np.where(np.abs(det) < 1e-14, 1e-14, det)[:, None]
    tan = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) / safe
    bit = -(e2 * d1[:, :1] - e1 * d2[:, :1]) / safe
    size = np.linalg.norm(np.cross(e1, e2), axis=1, keepdims=True)
    tan, bit = quat.normalize(tan) * size, quat.normalize(bit) * size
    ts, bs = np.zeros_like(v), np.zeros_like(v)
    for k in range(3):
        np.add.at(ts, f[:, k], tan)
        np.add.at(bs, f[:, k], bit)
    ts = quat.normalize(ts - n * np.sum(ts * n, 1, keepdims=True))
    bad = np.linalg.norm(ts, axis=1) < 0.5
    ts[bad] = quat.normalize(np.cross(n[bad], np.array([0.31, 0.9, 0.29])))
    w = np.where(np.sum(np.cross(n, ts) * bs, 1) < 0, -1.0, 1.0)
    return np.concatenate([ts, w[:, None]], 1)
