"""Building blocks for ruined interiors: chamfered blocks, walls with openings, columns, vaults, stairs.

Everything is collected per material, given ambient occlusion by casting rays inside the finished
building, and written as .glb files; colliders and the scene that holds it all are written beside them.
Needs Blender's Python for its ray casting (mathutils) and numpy.
"""
from __future__ import annotations

import pathlib
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "world"))
from meshkit import Mesh, unit, write_glb  # noqa: E402

UP = np.array([0.0, 1.0, 0.0])


def turn(yaw: float, pitch: float = 0.0, roll: float = 0.0) -> np.ndarray:
    a, b, c = np.radians([pitch, yaw, roll])
    rx = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    ry = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    rz = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return ry @ rx @ rz


class Building:
    def __init__(self, seed: int = 5) -> None:
        self.meshes: dict[str, Mesh] = {}
        self.colliders: list[dict] = []
        self.random = np.random.default_rng(seed)

    # ---- raw geometry --------------------------------------------------------------------

    def mesh(self, material: str) -> Mesh:
        return self.meshes.setdefault(material, Mesh())

    def _patch(self, material, corner, along, across, normal, tone, cell=1.6) -> None:
        """A flat rectangle cut into cells, so that occlusion has vertices to live on."""
        n = max(int(np.ceil(np.linalg.norm(along) / cell)), 1)
        m = max(int(np.ceil(np.linalg.norm(across) / cell)), 1)
        s, t = np.meshgrid(np.linspace(0, 1, n + 1), np.linspace(0, 1, m + 1), indexing="ij")
        pos = corner + s[..., None] * along + t[..., None] * across
        ids = np.arange((n + 1) * (m + 1)).reshape(n + 1, m + 1)
        a, b, c, d = ids[:-1, :-1].ravel(), ids[1:, :-1].ravel(), ids[1:, 1:].ravel(), ids[:-1, 1:].ravel()
        tri = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])
        if np.cross(along, across) @ normal < 0:
            tri = tri[:, ::-1]
        size = np.array([np.linalg.norm(along), np.linalg.norm(across)])
        uv = np.stack([s, t], -1).reshape(-1, 2) * size
        self.mesh(material).add(pos, np.tile(normal, (pos.shape[0] * pos.shape[1], 1)), uv, (1, 0, tone, 1), tri)

    def _facet(self, material, points, outward, tone) -> None:
        points = np.asarray(points, float)
        normal = unit(np.cross(points[1] - points[0], points[2] - points[0]))
        order = list(range(len(points)))
        if normal @ outward < 0:
            normal, order = -normal, order[::-1]
        tri = [(order[0], order[i], order[i + 1]) for i in range(1, len(order) - 1)]
        self.mesh(material).add(points, np.tile(normal, (len(points), 1)), points[:, :2], (1, 0, tone, 1), tri)

    def block(
        self, material, centre, size, rot=None, bevel=0.05, tone=None, solid=True, surface=None, skip="",
    ) -> None:
        """A block with worn edges. skip names faces nobody will see, for example "-y"."""
        centre, half = np.asarray(centre, float), np.asarray(size, float) / 2
        rot = np.eye(3) if rot is None else rot
        tone = self.random.uniform(0.25, 0.75) if tone is None else tone
        b = min(bevel, half.min() * 0.6)
        inner = half - b
        axes = np.eye(3)
        for axis in range(3):
            u, v = (axis + 1) % 3, (axis + 2) % 3
            for sign in (-1, 1):
                if f"{'+' if sign > 0 else '-'}{'xyz'[axis]}" in skip:
                    continue
                corner = axes[axis] * half[axis] * sign - axes[u] * inner[u] - axes[v] * inner[v]
                self._patch(
                    material, centre + rot @ corner, rot @ (axes[u] * inner[u] * 2), rot @ (axes[v] * inner[v] * 2),
                    rot @ (axes[axis] * sign), tone,
                )
        for axis in range(3):
            u, v = (axis + 1) % 3, (axis + 2) % 3
            for su in (-1, 1):
                for sv in (-1, 1):
                    p = [
                        axes[u] * su * half[u] + axes[v] * sv * inner[v] + axes[axis] * e * inner[axis] for e in (-1, 1)
                    ] + [
                        axes[u] * su * inner[u] + axes[v] * sv * half[v] + axes[axis] * e * inner[axis] for e in (1, -1)
                    ]
                    self._facet(material, [centre + rot @ q for q in p], rot @ (axes[u] * su + axes[v] * sv), tone + 0.12)
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    s = np.array([sx, sy, sz])
                    p = [np.where(np.arange(3) == k, half, inner) * s for k in range(3)]
                    self._facet(material, [centre + rot @ q for q in p], rot @ s, tone + 0.12)
        if solid:
            self.collide(centre, size, rot, surface)

    def span(self, material, low, high, **more) -> None:
        low, high = np.minimum(low, high).astype(float), np.maximum(low, high).astype(float)
        self.block(material, (low + high) / 2, high - low, **more)

    def collide(self, centre, size, rot=None, surface=None) -> None:
        self.colliders.append(
            {"kind": "box", "centre": np.asarray(centre, float), "size": np.asarray(size, float),
             "rot": np.eye(3) if rot is None else rot, "surface": surface or "rock"}
        )

    # ---- architecture --------------------------------------------------------------------

    def wall(self, material, start, end, low, high, thick=1.0, openings=(), pilasters=5.0, courses=(), surface=None) -> None:
        """A straight wall seen from above from start to end (x, z), along one axis. Openings are
        (from, to, sill, head) in metres along the wall and above `low`."""
        start, end = np.asarray(start, float), np.asarray(end, float)
        length = np.linalg.norm(end - start)
        way = (end - start) / length
        side = np.array([-way[1], way[0]])

        def piece(a, b, y0, y1, out=0.0, m=material, solid=True, bevel=0.05):
            if b - a < 0.02 or y1 - y0 < 0.02:
                return
            mid = start + way * (a + b) / 2
            wide = np.abs(way) * (b - a) + np.abs(side) * (thick + out * 2)
            self.block(m, (mid[0], (y0 + y1) / 2, mid[1]), (wide[0], y1 - y0, wide[1]), solid=solid, bevel=bevel, surface=surface, tone=0.5)

        cuts = sorted(openings)
        at = 0.0
        for a, b, sill, head in cuts:
            piece(at, a, low, high)
            piece(a, b, low, low + sill)
            piece(a, b, low + head, high)
            # The frame stands a little proud of the wall.
            for edge in (a - 0.22, b + 0.22):
                piece(edge - 0.22, edge + 0.22, low + max(sill - 0.3, 0), low + head + 0.45, 0.16, solid=False)
            piece(a - 0.44, b + 0.44, low + head, low + head + 0.45, 0.2, solid=False)
            at = b
        piece(at, length, low, high)
        if pilasters:
            count = max(int(round(length / pilasters)), 1)
            for i in range(count + 1):
                s = np.clip(length * i / count, 0.35, length - 0.35)
                if any(a - 0.9 < s < b + 0.9 for a, b, _, _ in cuts):
                    continue
                piece(s - 0.32, s + 0.32, low, high, 0.22, bevel=0.08, solid=False)
                piece(s - 0.45, s + 0.45, low, low + 0.7, 0.32, bevel=0.08, solid=False)
        for y in courses:
            if any(a < length and sill < y - low < head for a, b, sill, head in cuts):
                parts, last = [], 0.0
                for a, b, sill, head in cuts:
                    if sill < y - low < head:
                        parts.append((last, a - 0.44))
                        last = b + 0.44
                parts.append((last, length))
            else:
                parts = [(0.0, length)]
            for a, b in parts:
                piece(a, b, y - 0.14, y + 0.14, 0.14, solid=False)

    def column(self, material, x, z, low, high, radius=1.0, sides=16, broken=None) -> None:
        """Broken off at a height if `broken` is given."""
        top = broken or high
        profile = [
            (1.45, 0), (1.45, 0.45), (1.3, 0.55), (1.3, 0.95), (1.05, 1.15), (1.0, 1.5),
            (0.96, (top - low) * 0.5), (0.92, max(top - low - 1.7, 1.6)),
        ]
        if not broken:
            profile += [(0.95, high - low - 1.6), (1.12, high - low - 1.35), (1.1, high - low - 1.1), (1.5, high - low - 0.45), (1.55, high - low)]
        profile = np.array(sorted(profile, key=lambda p: p[1]))
        angles = np.linspace(0, 2 * np.pi, sides + 1)
        radii, ys = profile[:, 0] * radius, profile[:, 1] + low
        ring = np.stack([np.sin(angles), np.zeros(sides + 1), np.cos(angles)], 1)
        tone = self.random.uniform(0.3, 0.7)
        for k in range(len(ys) - 1):
            slope = np.array([ys[k + 1] - ys[k], radii[k] - radii[k + 1]])
            slope = slope / max(np.linalg.norm(slope), 1e-6)
            steps = max(int((ys[k + 1] - ys[k]) / 2.5), 1)
            for j in range(steps):
                r0, r1 = (np.interp(j / steps, [0, 1], radii[k : k + 2]), np.interp((j + 1) / steps, [0, 1], radii[k : k + 2]))
                y0, y1 = (np.interp(j / steps, [0, 1], ys[k : k + 2]), np.interp((j + 1) / steps, [0, 1], ys[k : k + 2]))
                pos = np.concatenate([ring * r0 + [x, y0, z], ring * r1 + [x, y1, z]])
                nor = np.tile(ring * slope[0] + UP * slope[1], (2, 1))
                a = np.arange(sides)
                tri = np.concatenate([np.stack([a, a + 1, a + sides + 2], 1), np.stack([a, a + sides + 2, a + sides + 1], 1)])
                self.mesh(material).add(pos, nor, np.zeros((len(pos), 2)), (1, 0, tone, 1), tri)
        if broken:
            jag = ring * radius * 0.92 + [x, top, z]
            jag[:, 1] += self.random.uniform(-0.5, 0.6, len(jag))
            jag[-1] = jag[0]
            pos = np.concatenate([jag, [[x, top + 0.1, z]]])
            a = np.arange(sides)
            self.mesh(material).add(pos, np.tile(UP, (len(pos), 1)), np.zeros((len(pos), 2)), (1, 0, tone, 1), np.stack([a, a + 1, np.full(sides, sides + 1)], 1))
        self.colliders.append({"kind": "cylinder", "centre": np.array([x, (low + top) / 2, z]), "radius": radius * 1.12, "height": top - low, "surface": "rock", "rot": np.eye(3)})

    def arch(self, material, left, right, spring, rise, deep=0.9, thick=0.8, parts=14, missing=()) -> None:
        """A pointed-round rib between two points (x, z) at height `spring`. missing: stones that fell."""
        left, right = np.asarray(left, float), np.asarray(right, float)
        way = (right - left) / 2
        half = np.linalg.norm(way)
        way = way / half
        middle = (left + right) / 2
        angles = np.linspace(np.pi, 0, parts + 1)
        for i in range(parts):
            if i in missing:
                continue
            a = (angles[i] + angles[i + 1]) / 2
            p = np.array([np.cos(a) * half, np.sin(a) * rise])
            q0, q1 = (np.array([np.cos(t) * half, np.sin(t) * rise]) for t in (angles[i], angles[i + 1]))
            long, tilt = np.linalg.norm(q1 - q0), np.arctan2(q1[1] - q0[1], q1[0] - q0[0])
            x_axis = np.array([way[0] * np.cos(tilt), np.sin(tilt), way[1] * np.cos(tilt)])
            z_axis = np.array([-way[1], 0, way[0]])
            y_axis = np.cross(z_axis, x_axis)
            centre = np.array([middle[0] + way[0] * p[0], spring + p[1], middle[1] + way[1] * p[0]])
            self.block(material, centre, (long * 1.06, thick, deep), np.stack([x_axis, y_axis, z_axis], 1), solid=False, bevel=0.07)

    def stair(self, material, start, end, low, high, width, step=0.17) -> None:
        """Steps from start to end (x, z), with one smooth ramp to walk on."""
        start, end = np.asarray(start, float), np.asarray(end, float)
        run = np.linalg.norm(end - start)
        way = (end - start) / run
        count = int(round((high - low) / step))
        tread, rise = run / count, (high - low) / count
        flat = lambda a, b: np.abs(way) * a + np.array([abs(way[1]), abs(way[0])]) * b  # noqa: E731
        for i in range(count):
            mid = start + way * (i + 0.5) * tread
            size = flat(tread * 1.02, width)
            top = low + (i + 1) * rise
            deep = min(0.5, top - low + 0.2)
            worn = self.random.uniform(-0.012, 0.012)
            self.block(material, (mid[0], top - deep / 2 + worn, mid[1]), (size[0], deep, size[1]), solid=False, bevel=0.025, skip="-y")
        angle = np.arctan2(high - low, run)
        x_axis = np.array([way[0] * np.cos(angle), np.sin(angle), way[1] * np.cos(angle)])
        z_axis = np.array([-way[1], 0, way[0]])
        y_axis = np.cross(z_axis, x_axis)
        centre = np.array([(start[0] + end[0]) / 2, (low + high) / 2, (start[1] + end[1]) / 2]) - y_axis * 0.5
        self.collide(centre, (run / np.cos(angle) + 0.1, 1.0, width), np.stack([x_axis, y_axis, z_axis], 1))

    def lump(self, material, centre, size, yaw=0.0, pitch=0.0, roll=0.0, solid=True, **more) -> None:
        self.block(material, centre, size, turn(yaw, pitch, roll), solid=solid, **more)

    # ---- output --------------------------------------------------------------------------

    def occlude(self, rays=20, reach=5.0) -> None:
        """Writes how closed in every vertex is into the red of its colour."""
        import bpy  # noqa: F401  (makes mathutils available)
        from mathutils import Vector
        from mathutils.bvhtree import BVHTree

        pos, tri, base = [], [], 0
        for name, mesh in self.meshes.items():
            if name in ("glass", "light"):
                continue
            arrays = mesh.arrays()
            pos.append(arrays["pos"])
            tri.append(arrays["tri"] + base)
            base += len(arrays["pos"])
        tree = BVHTree.FromPolygons(np.concatenate(pos).tolist(), np.concatenate(tri).tolist(), epsilon=0.0)
        golden = np.pi * (3 - np.sqrt(5))
        index = np.arange(rays) + 0.5
        height = np.sqrt(1 - index / rays)  # cosine weighted
        across = np.sqrt(index / rays)
        fan = np.stack([np.cos(index * golden) * across, height, np.sin(index * golden) * across], 1)
        for mesh in self.meshes.values():
            for part in mesh.parts:
                seen: dict[tuple, float] = {}
                for i, (p, n) in enumerate(zip(part["pos"], unit(part["nor"]))):
                    key = tuple(np.round(np.concatenate([p, n]), 2))
                    if key not in seen:
                        side = unit(np.cross(n, [0.31, 0.53, 0.79]))
                        frame = np.stack([side, n, np.cross(side, n)], 1)
                        from_here = Vector((p + n * 0.03).tolist())
                        shut = 0.0
                        for way in (frame @ fan.T).T:
                            hit = tree.ray_cast(from_here, Vector(way.tolist()), reach)[3]
                            if hit is not None:
                                shut += 1.0 - hit / reach
                        seen[key] = 1.0 - shut / rays
                    part["col"][i, 0] = seen[key]

    def write(self, folder: pathlib.Path, name: str) -> dict[str, int]:
        done = {}
        for material, mesh in self.meshes.items():
            write_glb(folder / f"{name}_{material}.glb", mesh.arrays(), f"{name}_{material}")
            done[material] = mesh.triangles
        return done


def write_scene(target: pathlib.Path, root: str, meshes: dict[str, tuple[str, str]], colliders: list[dict]) -> None:
    """A plain .tscn: one MeshInstance3D per material and one StaticBody3D per kind of ground.
    meshes: node name to (mesh path, material path)."""
    number = lambda v: f"{float(v):.4f}".rstrip("0").rstrip(".") or "0"  # noqa: E731
    external, inner, nodes = [], [], [f'[node name="{root}" type="Node3D"]']
    for index, (name, (mesh, material)) in enumerate(meshes.items()):
        external += [
            f'[ext_resource type="ArrayMesh" path="{mesh}" id="m{index}"]',
            f'[ext_resource type="Material" path="{material}" id="t{index}"]',
        ]
        nodes.append(
            f'[node name="{name}" type="MeshInstance3D" parent="."]\nmaterial_override = ExtResource("t{index}")\n'
            f'gi_mode = 0\nmesh = ExtResource("m{index}")'
        )
    for surface in sorted({c["surface"] for c in colliders}):
        body = f"Solid{surface.title()}"
        nodes.append(f'[node name="{body}" type="StaticBody3D" parent="."]\ncollision_mask = 0\nmetadata/surface = "{surface}"')
        for index, c in enumerate(c for c in colliders if c["surface"] == surface):
            key = f"{surface}_{index}"
            if c["kind"] == "box":
                inner.append(f'[sub_resource type="BoxShape3D" id="{key}"]\nsize = Vector3({", ".join(number(v) for v in c["size"])})\n')
            else:
                inner.append(f'[sub_resource type="CylinderShape3D" id="{key}"]\nheight = {number(c["height"])}\nradius = {number(c["radius"])}\n')
            cells = ", ".join(number(v) for v in [*c["rot"].reshape(-1), *c["centre"]])
            nodes.append(
                f'[node name="Shape{index}" type="CollisionShape3D" parent="{body}"]\n'
                f'transform = Transform3D({cells})\nshape = SubResource("{key}")'
            )
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text("[gd_scene format=3]\n\n" + "\n".join(external) + "\n\n" + "\n".join(inner) + "\n" + "\n\n".join(nodes) + "\n")
