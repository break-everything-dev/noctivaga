"""Very fast point-splat previews of a skinned mesh, for reading motion."""

from __future__ import annotations

import numpy as np
from PIL import Image, ImageDraw

from . import quat


class SplatBody:
    """Surface points with skin weights, drawn with a z-buffer in numpy."""

    def __init__(self, skel, verts, faces, joints, weights, count=45000, seed=1, colors=None):
        rng = np.random.default_rng(seed)
        faces = np.asarray(faces)
        a, b, c = (verts[faces[:, k]] for k in range(3))
        normal = np.cross(b - a, c - a)
        area = np.linalg.norm(normal, axis=1)
        pick = rng.choice(len(faces), count, p=area / area.sum())
        u, v = rng.random(count), rng.random(count)
        flip = u + v > 1
        u[flip], v[flip] = 1 - u[flip], 1 - v[flip]
        bary = np.stack([1 - u - v, u, v], 1)
        tri = faces[pick]
        self.points = np.einsum("ij,ijk->ik", bary, verts[tri])
        self.normals = quat.normalize(normal[pick])
        lead = tri[np.arange(count), bary.argmax(1)]
        self.joints, self.weights = joints[lead], weights[lead]
        self.colors = np.full((count, 3), 0.75) if colors is None else colors[lead]
        rot, pos = skel.rest_global()
        self.inverse = np.linalg.inv(skel.matrices(rot, pos))
        self.skel = skel

    def pose(self, rot, pos):
        m = self.skel.matrices(rot, pos) @ self.inverse
        blended = np.einsum("ij,ijkl->ikl", self.weights, m[self.joints])
        p = np.einsum("ikl,il->ik", blended[:, :3, :3], self.points) + blended[:, :3, 3]
        n = quat.normalize(np.einsum("ikl,il->ik", blended[:, :3, :3], self.normals))
        return p, n


def draw(points, normals, colors, yaw, center, scale, size, extra=()):
    """yaw 0 sees the front (+Z), 180 the back. extra: line segments (a, b, colour, width)."""
    w, h = size
    a = np.radians(yaw)
    right, toward = np.array([np.cos(a), 0, -np.sin(a)]), np.array([np.sin(a), 0, np.cos(a)])
    rel = points - center
    x, y, z = rel @ right, rel[:, 1], rel @ toward
    px = (w / 2 + x * scale).astype(int)
    py = (h / 2 - y * scale).astype(int)
    light = quat.normalize(right * -0.5 + toward * 0.6 + np.array([0, 0.7, 0]))
    shade = 0.25 + 0.75 * np.clip(normals @ light, 0, 1)
    rgb = (np.clip(colors * shade[:, None], 0, 1) * 255).astype(np.uint8)
    image = np.full((h, w, 3), 24, np.uint8)
    order = np.argsort(z)
    for dx in (0, 1):
        for dy in (0, 1):
            ok = (px + dx >= 0) & (px + dx < w) & (py + dy >= 0) & (py + dy < h)
            ok = order[ok[order]]
            image[py[ok] + dy, px[ok] + dx] = rgb[ok]
    picture = Image.fromarray(image)
    pen = ImageDraw.Draw(picture)
    for start, end, colour, width in extra:
        s, e = (np.asarray(v) - center for v in (start, end))
        pen.line([(w / 2 + s @ right * scale, h / 2 - s[1] * scale),
                  (w / 2 + e @ right * scale, h / 2 - e[1] * scale)], fill=colour, width=width)
    return picture


def sheet(body, clips, path, frames=8, yaws=(215,), cell=(150, 200), scale=88, center_y=0.95, staff=None):
    """One row per clip and yaw; follows the pelvis sideways."""
    rows = [(n, c, y) for n, c in clips for y in yaws]
    out = Image.new("RGB", (cell[0] * frames, cell[1] * len(rows)))
    pen = ImageDraw.Draw(out)
    for r, (name, clip, yaw) in enumerate(rows):
        rot, pos = clip.fk()
        picks = np.linspace(0, len(clip) - 1, frames).round().astype(int)
        for k, f in enumerate(picks):
            p, n = body.pose(rot[f], pos[f])
            middle = pos[f, 1].copy()
            middle[1] = center_y
            lines = [((middle[0] - .6, 0, middle[2] - .6), (middle[0] + .6, 0, middle[2] + .6), (60, 60, 60), 1)]
            if staff:
                lines += staff(clip, rot[f], pos[f])
            out.paste(draw(p, n, body.colors, yaw, middle, scale, cell, lines), (k * cell[0], r * cell[1]))
        pen.text((4, r * cell[1] + 4), f"{name}  {clip.seconds:.2f}s", fill=(255, 200, 120))
    out.save(path)
