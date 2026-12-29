"""Sculpting with signed distance fields.

A Sculpt is an ordered list of masses. Masses melt into each other (`k` is the
blend radius in metres), can be carved away, and can be displaced. The same
field is meshed for the model and sampled again per texel for its normal map,
so detail finer than the triangles is never lost.
"""

from __future__ import annotations

import numpy as np

from . import quat


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * h * k / 6


def ellipsoid(center, radii, rot=None):
    c, r = np.asarray(center, float), np.asarray(radii, float)
    back = None if rot is None else quat.inv(rot)

    def f(p):
        q = p - c
        if back is not None:
            q = quat.rotate(back, q)
        k0 = np.linalg.norm(q / r, axis=-1)
        k1 = np.linalg.norm(q / (r * r), axis=-1)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-9)

    return f, c - r.max(), c + r.max()


def capsule(a, b, ra, rb=None):
    a, b = np.asarray(a, float), np.asarray(b, float)
    rb = ra if rb is None else rb

    def f(p):
        ab = b - a
        h = np.clip((p - a) @ ab / max(ab @ ab, 1e-12), 0, 1)
        return np.linalg.norm(p - a - h[..., None] * ab, axis=-1) - (ra + (rb - ra) * h)

    r = max(ra, rb)
    return f, np.minimum(a, b) - r, np.maximum(a, b) + r


def _culler(a, b, reach, pad=0.10):
    """Which segments matter to a compact batch of points; all of them if none is near."""
    lo = np.minimum(a, b) - reach[:, None] - pad
    hi = np.maximum(a, b) + reach[:, None] + pad

    def near(p):
        flat = p.reshape(-1, 3)
        if not len(flat):
            return []
        low, high = flat.min(0), flat.max(0)
        hit = np.nonzero(np.all((lo <= high) & (hi >= low), 1))[0]
        return hit if len(hit) else range(len(a))

    return near


def tube(points, radii, samples=24, flat=None, up=(0, 0, 1)):
    """A smooth tapering tube through points. flat: (across, up) radius factors."""
    pts = catmull(points, samples)
    # Radii need not be as many as the points: both run from end to end.
    rad = np.interp(np.linspace(0, 1, len(pts)), np.linspace(0, 1, len(radii)), radii)
    a, b = pts[:-1], pts[1:]
    up = np.asarray(up, float)

    skip = _culler(a, b, np.maximum(rad[:-1], rad[1:]) * (1 if flat is None else max(max(flat), 1)))

    def f(p):
        best = np.full(p.shape[:-1], 1e9)
        for i in skip(p):
            ab = b[i] - a[i]
            h = np.clip((p - a[i]) @ ab / max(ab @ ab, 1e-12), 0, 1)
            q = p - a[i] - h[..., None] * ab
            r = rad[i] + (rad[i + 1] - rad[i]) * h
            if flat is None:
                d = np.linalg.norm(q, axis=-1) - r
            else:
                y = quat.normalize(ab)
                x = quat.normalize(np.cross(y, up))
                z = np.cross(x, y)
                s = np.sqrt((q @ x / flat[0]) ** 2 + (q @ z / flat[1]) ** 2 + (q @ y) ** 2)
                d = (s - r) * min(flat)
            best = np.minimum(best, d)
        return best

    r = rad.max() * (1 if flat is None else max(max(flat), 1))
    return f, pts.min(0) - r, pts.max(0) + r


def loft(points, across, front, back=None, up=(0, 0, 1), power=2.0, samples=10):
    """Limb or trunk: elliptical sections along a smooth path.

    across: half-widths at each point; front/back: half-depths towards +up/-up.
    """
    back = front if back is None else back
    pts = catmull(points, samples)
    prof = catmull(np.stack([across, front, back], 1), samples)
    a, b = pts[:-1], pts[1:]
    up = np.asarray(up, float)

    skip = _culler(a, b, np.maximum(prof[:-1], prof[1:]).max(1))

    # One measure for all pieces: by their own lengths a long one would win beyond the end of a short one.
    reach = .4 * np.linalg.norm(b - a, axis=1).mean()

    def f(p):
        # Every piece measures the point in its own section; those whose stretch it lies in, or nearly, are
        # averaged. Taking the nearest instead would leave a step at every joint.
        found = []
        for i in skip(p):
            ab = b[i] - a[i]
            length = np.linalg.norm(ab)
            y = ab / length
            x = quat.normalize(np.cross(y, up))
            z = np.cross(x, y)
            q = p - a[i]
            along = q @ y
            at = np.clip(i + along / length, 0, len(a))
            k = np.minimum(at.astype(int), len(a) - 1)
            r = prof[k] + (prof[k + 1] - prof[k]) * (at - k)[..., None]
            u, v = q @ x, q @ z
            rv = np.where(v > 0, r[..., 1], r[..., 2])
            s = (np.abs(u / r[..., 0]) ** power + np.abs(v / rv) ** power) ** (1 / power)
            over = np.abs(along - np.clip(along, 0, length))
            beyond = np.where(along < 0, over * (i == 0), over * (i == len(a) - 1))
            found.append(((s - 1) * np.minimum(r[..., 0], rv), (over / reach) ** 2, beyond))
        if not found:
            return np.full(p.shape[:-1], 1e9)
        d, far, beyond = (np.stack(c) for c in zip(*found))
        nearest = far.argmin(0)[None]
        weight = np.exp(np.maximum(np.take_along_axis(far, nearest, 0) - far, -60))
        d = (d * weight).sum(0) / weight.sum(0)
        beyond = np.take_along_axis(beyond, nearest, 0)[0]
        return np.where(beyond > 0, np.hypot(np.maximum(d, 0), beyond), d)

    r = prof.max()
    return f, pts.min(0) - r, pts.max(0) + r


def box(center, half, rot=None, round_=0.0):
    c, h = np.asarray(center, float), np.asarray(half, float) - round_
    back = None if rot is None else quat.inv(rot)

    def f(p):
        q = p - c
        if back is not None:
            q = quat.rotate(back, q)
        q = np.abs(q) - h
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - round_

    r = np.linalg.norm(h) + round_
    return f, c - r, c + r


def half_space(point, normal):
    """Solid on the side the normal points away from."""
    c, n = np.asarray(point, float), quat.normalize(np.asarray(normal, float))
    return (lambda p: (p - c) @ n), np.full(3, -99.0), np.full(3, 99.0)


def catmull(points, samples):
    """Centripetal-ish Catmull-Rom through control points."""
    p = np.asarray(points, float)
    if len(p) == 2:
        return p[0] + (p[1] - p[0]) * np.linspace(0, 1, max(2, samples // 4))[:, None]
    ext = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out, per = [], max(1, samples // (len(p) - 1))
    for i in range(1, len(ext) - 2):
        t = np.linspace(0, 1, per, endpoint=False)[:, None]
        a, b, c, d = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2
                          + (3 * b - a - 3 * c + d) * t**3))
    out.append(p[-1:])
    return np.vstack(out)


class Sculpt:
    """Ordered masses. mirror=True makes every off-centre addition symmetric in X."""

    def __init__(self):
        self.ops = []

    def _push(self, kind, shape, k, mirror):
        f, lo, hi = shape
        self.ops.append((kind, f, np.asarray(lo) - k, np.asarray(hi) + k, k))
        if mirror:
            flip = np.array([-1, 1, 1.0])
            lo2, hi2 = np.array(lo, float), np.array(hi, float)
            lo2[0], hi2[0] = -hi[0], -lo[0]
            self.ops.append((kind, lambda p, f=f: f(p * flip), lo2 - k, hi2 + k, k))
        return self

    def add(self, shape, k=0.03, mirror=False):
        return self._push("add", shape, k, mirror)

    def cut(self, shape, k=0.01, mirror=False):
        return self._push("cut", shape, k, mirror)

    def keep(self, shape, k=0.0, mirror=False):
        """Intersect."""
        return self._push("keep", shape, k, mirror)

    def displace(self, fn):
        """fn(points) -> metres to add outwards."""
        self.ops.append(("displace", fn, None, None, 0))
        return self

    def merge(self, other, k=0.02):
        # Asked exactly: its rough answer outside of its box would leave a line where the box ends.
        self.ops.append(("add", lambda p: other(p, near=True), *other.bounds(), k))
        return self

    def carve(self, other, k=0.004):
        self.ops.append(("cut", lambda p: other(p, near=True), *other.bounds(), k))
        return self

    def shell(self, thickness):
        self.ops.append(("shell", None, None, None, thickness))
        return self

    def bounds(self):
        lo = np.min([o[2] for o in self.ops if o[0] == "add"], 0)
        hi = np.max([o[3] for o in self.ops if o[0] == "add"], 0)
        return lo, hi

    def __call__(self, p, near=False):
        """Distances. near=True promises that every point is close to the surface,
        which lets whole masses be skipped."""
        p = np.asarray(p, float)
        shape = p.shape[:-1]
        p = p.reshape(-1, 3)
        d = np.full(len(p), 0.5 if near else 1.0)
        if not len(p):
            return d.reshape(shape)
        lowest, highest = p.min(0), p.max(0)
        for kind, f, lo, hi, k in self.ops:
            if kind == "displace":
                skin = np.abs(d) < 0.06
                if skin.any():
                    d[skin] -= f(p[skin])
                continue
            if kind == "shell":
                d = np.maximum(d, -(d + k))
                continue
            if kind == "keep":
                d = -smin(-d, -f(p), k)
                continue
            # A soft joint reaches as far as its softness; cut off earlier it would leave a step.
            pad = max(0.03, k)
            if near and (np.any(lo - pad > highest) or np.any(hi + pad < lowest)):
                continue
            box_ = np.all((p > lo - pad) & (p < hi + pad), 1)
            if kind == "add" and not near:
                # Outside its box a mass still bounds the distance from above.
                away = ~box_
                gap = np.linalg.norm(np.maximum(np.maximum(lo - p[away], p[away] - hi), 0), axis=1)
                d[away] = np.minimum(d[away], gap + pad * 0.5)
            if not box_.any():
                continue
            value = f(p[box_])
            d[box_] = smin(d[box_], value, k) if kind == "add" else -smin(-d[box_], value, k)
        return d.reshape(shape)

    def gradient(self, p, eps=0.0015):
        """Unit normals from four samples at the corners of a tetrahedron."""
        p = np.asarray(p, float)
        g = np.zeros_like(p)
        for corner in ((1, 1, 1), (1, -1, -1), (-1, 1, -1), (-1, -1, 1)):
            g += self(p + eps * np.array(corner), True)[..., None] * np.array(corner, float)
        return quat.normalize(g)

    def project(self, p, steps=3, limit=0.03):
        """Walk points onto the surface."""
        start = np.array(p, float)
        p = start.copy()
        for _ in range(steps):
            p -= self(p, True)[..., None] * self.gradient(p) * 0.9
            move = p - start
            size = np.linalg.norm(move, axis=-1, keepdims=True)
            p = start + move * np.minimum(1, limit / np.maximum(size, 1e-9))
        return p

    def refine(self, p, limit=0.012, block=0.08):
        """Project points and take their normals, block by block; for texels."""
        p = np.asarray(p, float)
        cell = np.floor((p - p.min(0)) / block).astype(int)
        key = cell[:, 0] * 10_000 + cell[:, 1] * 100 + cell[:, 2]
        order = np.argsort(key, kind="stable")
        out, normal = np.empty_like(p), np.empty_like(p)
        cuts = np.nonzero(np.diff(key[order]))[0] + 1
        for part in np.split(order, cuts):
            out[part] = self.project(p[part], 1, limit)
            normal[part] = self.gradient(out[part], 0.001)
        return out, normal

    def _sample(self, idx, lo, step, near, block=0.12):
        """Values at grid indices, taken in compact blocks so that distant masses are skipped."""
        out = np.empty(len(idx))
        cell = idx // max(2, int(block / step))
        key = cell[:, 0] * 1_000_000 + cell[:, 1] * 1000 + cell[:, 2]
        order = np.argsort(key, kind="stable")
        for part in np.split(order, np.nonzero(np.diff(key[order]))[0] + 1):
            out[part] = self(lo + idx[part] * step, near)
        return out

    def mesh(self, voxel=0.008, coarse=4, bounds=None):
        """Marching cubes, evaluating finely only near the surface. coarse: a power of two."""
        from scipy.ndimage import zoom
        from skimage.measure import marching_cubes

        lo, hi = bounds or self.bounds()
        lo, hi = np.asarray(lo, float) - 3 * voxel, np.asarray(hi, float) + 3 * voxel
        n = np.ceil((hi - lo) / (voxel * coarse)).astype(int) + 1
        step = voxel * coarse
        field = self._sample(np.argwhere(np.ones(n, bool)), lo, step, False).reshape(n).astype(np.float32)
        while step > voxel * 1.01:
            # Halve the grid and look again only where the surface can be.
            n = (n - 1) * 2 + 1
            band = step * 1.9
            field = zoom(field, n / np.array(field.shape), order=1, grid_mode=False).astype(np.float32)
            step /= 2
            idx = np.argwhere(np.abs(field) < band)
            field[tuple(idx.T)] = self._sample(idx, lo, step, True)
        verts, faces, _, _ = marching_cubes(field, 0.0)
        return keep_large(verts * voxel + lo, faces)


def keep_large(verts, faces, share=0.01):
    """Drop bubbles and specks: components with under `share` of the vertices."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components

    n = len(verts)
    e = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]]])
    _, label = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), directed=False)
    good = np.bincount(label) >= share * n
    keep = good[label]
    index = np.cumsum(keep) - 1
    return verts[keep], index[faces[keep[faces[:, 0]]]]
