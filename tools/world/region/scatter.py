"""Places the scatter kit. Every rule gives a density and a mask; solid things keep clear of the ways."""
import numpy as np
from scipy.spatial import cKDTree

COLUMNS = 9  # x, y, z, up_x, up_y, up_z, yaw, scale, random


class Scatter:
    def __init__(self, land, kit: dict) -> None:
        self.land, self.kit = land, kit
        self.placed: dict[str, list[np.ndarray]] = {}
        self.solid = np.zeros((0, 3))  # x, z, radius
        self.cover = np.zeros_like(land.height)

    def run(self) -> None:
        for index, rule in enumerate(self.land.layout.get("scatter", [])):
            self._rule(rule, index)

    def _names(self, rule: dict, index: int) -> tuple[list[str], np.ndarray]:
        kind = rule.get("kit")
        if isinstance(kind, dict):
            names, weights = list(kind), np.array(list(kind.values()), float)
        else:
            names = [n for k in ([kind] if isinstance(kind, str) else kind) for n in self.kit["groups"].get(k, [k])]
            weights = np.ones(len(names))
        for name in names:
            if name not in self.kit["items"]:
                raise SystemExit(f"layout error in scatter[{index}]: nothing in the kit is called {name!r}")
        return names, weights / weights.sum()

    def _row(self, rule: dict, index: int) -> None:
        """Things set out along a line, turned to follow it: hedges, posts, kerbs."""
        from .terrain import spline

        land, row = self.land, rule["row"]
        rng = np.random.default_rng([land.layout["seed"], 6000 + index])
        names, weights = self._names(rule, index)
        curve = spline(row["points"], row["spacing"])
        tangent = np.gradient(curve, axis=0)
        keep = np.ones(len(curve), bool)
        for x, z, radius in row.get("gaps", []):
            keep &= np.hypot(curve[:, 0] - x, curve[:, 1] - z) > radius
        curve, tangent = curve[keep], tangent[keep]
        curve = curve + rng.normal(0, row.get("jitter", 0.1), curve.shape)
        low, high = rule.get("scale", [0.95, 1.05])
        yaw = np.arctan2(-tangent[:, 1], tangent[:, 0]) + np.pi * rng.integers(0, 2, len(curve))
        scale = rng.uniform(low, high, len(curve))
        which = rng.choice(len(names), len(curve), p=weights)
        rows = np.column_stack(
            [curve[:, 0], land.sample(land.height, curve), curve[:, 1], np.zeros(len(curve)), np.ones(len(curve)), np.zeros(len(curve)), yaw, scale, rng.random(len(curve))]
        ).astype(np.float32)
        for k, name in enumerate(names):
            if (which == k).any():
                self.placed.setdefault(name, []).append(rows[which == k])
                if self.kit["items"][name].get("solid"):
                    radius = self.kit["items"][name]["radius"] * scale[which == k]
                    self.solid = np.vstack([self.solid, np.column_stack([curve[which == k], radius])])

    def _rule(self, rule: dict, index: int) -> None:
        if "row" in rule:
            self._row(rule, index)
            return
        land = self.land
        rng = np.random.default_rng([land.layout["seed"], 5000 + index])
        names, weights = self._names(rule, index)
        density = rule["density"] / 100.0  # per square metre
        spacing = 1.0 / np.sqrt(density)
        half = np.array(land.size) / 2
        mask = land.mask(rule, 400 + index)
        gx = np.arange(-half[0], half[0], spacing)
        gz = np.arange(-half[1], half[1], spacing)
        x, z = np.meshgrid(gx, gz)
        points = np.stack([x.ravel(), z.ravel()], 1)
        points += rng.uniform(0, spacing, points.shape)
        inside = (np.abs(points) < half - 1.5).all(1)
        points = points[inside]
        points = points[rng.random(len(points)) < land.sample(mask, points)]
        if not len(points):
            return
        low, high = rule.get("scale", [0.8, 1.25])
        # Many small ones, few large ones: squares and boulder fields both look planted otherwise.
        scale = low * (high / low) ** (rng.random(len(points)) ** rule.get("bias", 1.6))
        which = rng.choice(len(names), len(points), p=weights)
        # Whatever would stand in front of the camera stays low beside the way.
        low_within = np.array([self.kit["items"][n].get("low_near_path", 0.0) for n in names])[which]
        low_within = np.full(len(points), rule["low_near_path"]) if "low_near_path" in rule else low_within
        off = land.sample(land.path_distance, points)
        scale = scale * np.where(low_within > 0, 0.42 + 0.58 * np.clip((off - 1.0) / np.maximum(low_within - 1.0, 0.1), 0, 1), 1.0)
        radius = np.array([self.kit["items"][n]["radius"] for n in names])[which] * scale
        solid = np.array([self.kit["items"][n].get("solid", False) for n in names])[which] & (radius > 0.3)
        clear = rule.get("clear", 0.8)
        keep = ~(solid & (land.sample(land.path_distance, points) < radius + clear))
        for hole in land.layout.get("fire_holes", []):
            keep &= np.hypot(*(points - hole["at"]).T) > hole.get("clear", 3.0) + radius
        for piece in land.layout.get("set_pieces", []) + land.layout.get("markers", []):
            if piece.get("clear"):
                keep &= np.hypot(*(points - piece["at"]).T) > piece["clear"] + radius
        if len(self.solid):
            distance, nearest = cKDTree(self.solid[:, :2]).query(points)
            keep &= distance > (self.solid[nearest, 2] + radius) * rule.get("overlap", 0.75)
        points, scale, which, radius, solid = (a[keep] for a in (points, scale, which, radius, solid))
        if solid.any() and rule.get("overlap", 0.75) > 0:
            # Thin out collisions within the rule itself, largest first.
            order = np.argsort(-radius)
            points, scale, which, radius, solid = (a[order] for a in (points, scale, which, radius, solid))
            keep = np.ones(len(points), bool)
            for a, b in cKDTree(points).query_pairs(radius.max() * 2, output_type="ndarray"):
                if keep[a] and keep[b] and np.hypot(*(points[a] - points[b])) < (radius[a] + radius[b]) * 0.7:
                    keep[max(a, b)] = False
            points, scale, which, radius, solid = (a[keep] for a in (points, scale, which, radius, solid))
        self.solid = np.vstack([self.solid, np.column_stack([points[solid], radius[solid]])])
        ground = land.sample(land.height, points)
        slope_x, slope_z = land.sample(land.normal_x, points), land.sample(land.normal_z, points)
        yaw, tint = rng.uniform(0, 2 * np.pi, len(points)), rng.random(len(points))
        for k, name in enumerate(names):
            mine = which == k
            if not mine.any():
                continue
            item = self.kit["items"][name]
            align = item.get("align", 0.5)
            up = np.stack([slope_x * align, np.ones(len(points)), slope_z * align], 1)[mine]
            up /= np.linalg.norm(up, axis=1, keepdims=True)
            sink = rule.get("sink", 0.0) * scale[mine]
            rows = np.column_stack(
                [points[mine][:, 0], ground[mine] - sink, points[mine][:, 1], up, yaw[mine], scale[mine], tint[mine]]
            )
            self.placed.setdefault(name, []).append(rows.astype(np.float32))
            if item.get("cover"):
                self._stamp(points[mine], radius[mine], item["cover"])

    def _stamp(self, points, radii, amount: float) -> None:
        """Remembers where a crouching man is hidden by leaves."""
        half = np.array(self.land.size) / 2
        for (x, z), r in zip(points, radii):
            i0, i1 = int(x - r + half[0]), int(x + r + half[0]) + 2
            j0, j1 = int(z - r + half[1]), int(z + r + half[1]) + 2
            i0, j0 = max(i0, 0), max(j0, 0)
            patch = self.cover[j0:j1, i0:i1]
            d = np.hypot(self.land.x[j0:j1, i0:i1] - x, self.land.z[j0:j1, i0:i1] - z)
            np.maximum(patch, np.where(d <= r + 0.4, amount, 0), out=patch)
