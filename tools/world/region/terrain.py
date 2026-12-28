"""Height field and masks. World axes: x to the right (east), z towards the viewer (south); -z is north."""
import numpy as np
from scipy.interpolate import splev, splprep
from scipy.ndimage import distance_transform_edt, gaussian_filter
from scipy.spatial import cKDTree

from .noise import Noise, smoothstep


def spline(points, spacing: float = 1.0, closed: bool = False) -> np.ndarray:
    """Smooth curve through the points, resampled evenly."""
    points = np.asarray(points, float)
    if closed:
        points = np.vstack([points, points[:1]])
    if len(points) == 2:
        t = np.linspace(0, 1, 64)[:, None]
        dense = points[0] * (1 - t) + points[1] * t
    else:
        tck, _ = splprep(points.T, s=0, k=min(3, len(points) - 1), per=closed)
        dense = np.stack(splev(np.linspace(0, 1, 64 * len(points)), tck), 1)
    length = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(dense, axis=0), axis=1))])
    even = np.linspace(0, length[-1], max(int(length[-1] / spacing), 2))
    return np.stack([np.interp(even, length, dense[:, i]) for i in range(dense.shape[1])], 1)


class Land:
    """The working state of one bake. Arrays are indexed [z, x], one sample per metre."""

    def __init__(self, layout: dict) -> None:
        self.layout = layout
        self.size = layout["size"]
        self.noise = Noise(layout["seed"])
        half_x, half_z = self.size[0] / 2, self.size[1] / 2
        axis_x = np.arange(self.size[0] + 1, dtype=np.float32) - half_x
        axis_z = np.arange(self.size[1] + 1, dtype=np.float32) - half_z
        self.x, self.z = np.meshgrid(axis_x, axis_z)
        self.height = np.zeros_like(self.x)
        self.path_distance = np.full(self.x.shape, 1e3, np.float32)
        self.path_mask = np.zeros_like(self.x)
        self.paths: dict[str, dict] = {}

    # ---- helpers -------------------------------------------------------------------------

    def sample(self, field: np.ndarray, points) -> np.ndarray:
        points = np.atleast_2d(np.asarray(points, float))
        u = np.clip(points[:, 0] + self.size[0] / 2, 0, self.size[0] - 1e-3)
        v = np.clip(points[:, 1] + self.size[1] / 2, 0, self.size[1] - 1e-3)
        i, j = u.astype(int), v.astype(int)
        fu, fv = u - i, v - j
        return (
            field[j, i] * (1 - fu) * (1 - fv) + field[j, i + 1] * fu * (1 - fv)
            + field[j + 1, i] * (1 - fu) * fv + field[j + 1, i + 1] * fu * fv
        )

    def to_curve(self, curve: np.ndarray, reach: float) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
        """Distance to a curve, position along it (index) and signed side (left of travel positive)."""
        tree = cKDTree(curve[:, :2])
        low, high = curve[:, :2].min(0) - reach, curve[:, :2].max(0) + reach
        near = (self.x >= low[0]) & (self.x <= high[0]) & (self.z >= low[1]) & (self.z <= high[1])
        distance = np.full(self.x.shape, 1e6, np.float32)
        along = np.zeros(self.x.shape, np.int32)
        points = np.stack([self.x[near], self.z[near]], 1)
        if len(points):
            d, k = tree.query(points, distance_upper_bound=reach, workers=1)
            found = np.isfinite(d)
            distance[near] = np.where(found, d, 1e6)
            along[near] = np.where(found, k, 0)
        tangent = np.gradient(curve[:, :2], axis=0)
        side = (self.x - curve[along, 0]) * tangent[along, 1] - (self.z - curve[along, 1]) * tangent[along, 0]
        return distance, along, np.sign(side)

    def area(self, spec: dict | None) -> np.ndarray | float:
        """1 inside, 0 outside, soft in between. See docs/WORLD.md for the forms."""
        if spec is None:
            return 1.0
        soft = spec.get("falloff", 20.0)
        if "circle" in spec:
            cx, cz, radius = spec["circle"]
            wobble = self.noise.fbm(self.x, self.z, max(radius * 0.6, 8), 3, salt=91) * radius * spec.get("ragged", 0.15)
            mask = 1 - smoothstep(radius - soft / 2, radius + soft / 2, np.hypot(self.x - cx, self.z - cz) + wobble)
        elif "polygon" in spec:
            import cv2

            inside = np.zeros(self.x.shape, np.uint8)
            corners = np.asarray(spec["polygon"], float) + [self.size[0] / 2, self.size[1] / 2]
            cv2.fillPoly(inside, [np.round(corners).astype(np.int32)], 1)
            signed = distance_transform_edt(inside) - distance_transform_edt(1 - inside)
            mask = smoothstep(-soft / 2, soft / 2, signed)
        elif "along" in spec:
            curve = self.paths[spec["along"]]["curve"] if isinstance(spec["along"], str) else spline(spec["along"])
            width = spec.get("width", 20.0)
            distance, _, _ = self.to_curve(curve, width / 2 + soft)
            mask = 1 - smoothstep(width / 2, width / 2 + soft, distance)
        elif "band" in spec:
            axis = self.x if spec["band"] == "x" else self.z
            mask = smoothstep(spec["from"] - soft / 2, spec["from"] + soft / 2, axis) * (
                1 - smoothstep(spec["to"] - soft / 2, spec["to"] + soft / 2, axis)
            )
        else:
            raise SystemExit(f"layout error: area needs circle, polygon, along or band, got {list(spec)}")
        return 1 - mask if spec.get("invert") else mask

    # ---- features ------------------------------------------------------------------------

    def build(self) -> None:
        base = self.layout.get("base", {})
        self.height += base.get("height", 0.0)
        tilt = base.get("tilt", [0, 0])
        self.height += self.x * tilt[0] + self.z * tilt[1]
        for index, feature in enumerate(self.layout.get("features", [])):
            getattr(self, "_" + feature["type"])(feature, index + 1)
        self._border(self.layout.get("border", {}))
        # A trace of thermal smoothing takes the needle points off without losing the crests.
        self.height = self.height * 0.6 + gaussian_filter(self.height, 0.8) * 0.4
        self.height = np.round(self.height * 128) / 128

    def _noise(self, f: dict, salt: int) -> None:
        n = self.noise.fbm(self.x, self.z, f["scale"], f.get("octaves", 4), f.get("kind", "fbm"), f.get("gain", 0.5), salt)
        self.height += n * f["amp"] * self.area(f.get("area"))

    def _dunes(self, f: dict, salt: int) -> None:
        """Crests that lean downwind: long back, short slip face."""
        angle = np.radians(f.get("wind", 30.0))
        length = f["wavelength"]
        warp = self.noise.fbm(self.x, self.z, length * 2.6, 3, salt=salt) * f.get("wander", 0.6)
        phase = (self.x * np.cos(angle) + self.z * np.sin(angle)) / length + warp
        t = np.mod(phase, 1.0)
        back = f.get("back", 0.7)
        rise = np.where(t < back, smoothstep(0, back * 1.12, t), 1 - smoothstep(back - 0.06, 1.0, t))
        amount = 0.55 + 0.45 * self.noise.fbm(self.x, self.z, length * 1.7, 2, salt=salt + 40)
        self.height += (rise * f["amp"] * amount) * self.area(f.get("area"))

    def _ridge(self, f: dict, salt: int) -> None:
        reach = f["width"]
        distance, along, _ = self.to_curve(spline(f["points"]), reach * 1.6)
        ragged = self.noise.fbm(self.x, self.z, max(reach * 0.5, 8), 4, "ridged", salt=salt) * f.get("ragged", 0.35)
        t = np.clip(1 - distance / (reach * (1 + ragged * 0.6)), 0, 1)
        shape = {"sharp": t**1.15, "round": smoothstep(0, 1, t), "mesa": smoothstep(0.12, 0.5, t)}[f.get("profile", "round")]
        ends = 1.0
        if f.get("taper", 0.2):
            total = len(spline(f["points"]))
            s = along / max(total - 1, 1)
            ends = smoothstep(0, f.get("taper", 0.2), s) * (1 - smoothstep(1 - f.get("taper", 0.2), 1, s))
        self.height += f["height"] * shape * (1 + ragged * 0.5) * ends

    def _valley(self, f: dict, salt: int) -> None:
        curve = spline(f["points"])
        floor, wall = f["width"] / 2, f.get("wall", f["width"])
        distance, along, _ = self.to_curve(curve, floor + wall * 1.5)
        ragged = self.noise.fbm(self.x, self.z, max(wall, 10), 4, salt=salt) * f.get("ragged", 0.3) * wall
        t = smoothstep(0, 1, 1 - np.clip((distance + ragged - floor) / wall, 0, 1))
        s = along / max(len(curve) - 1, 1)
        taper = f.get("taper", 0.0)
        ends = smoothstep(0, taper, s) * (1 - smoothstep(1 - taper, 1, s)) if taper else 1.0
        self.height -= f["depth"] * t * ends

    def _cliff(self, f: dict, salt: int) -> None:
        """Raises the ground to the left of the line, over `width` metres, fading back after `reach`."""
        curve = spline(f["points"])
        width, reach = f.get("width", 6.0), f.get("reach", 60.0)
        distance, along, side = self.to_curve(curve, reach + width)
        ragged = self.noise.fbm(self.x, self.z, 14, 4, "ridged", salt=salt) * f.get("ragged", 3.0)
        signed = distance * side + ragged
        rise = smoothstep(-width / 2, width / 2, signed) * (1 - smoothstep(reach * 0.4, reach, np.where(side > 0, distance, 0)))
        s = along / max(len(curve) - 1, 1)
        taper = f.get("taper", 0.15)
        ends = smoothstep(0, taper, s) * (1 - smoothstep(1 - taper, 1, s)) if taper else 1.0
        self.height += np.where(distance < 1e5, f["height"] * rise * ends, 0)

    def _hill(self, f: dict, salt: int, sign: float = 1.0) -> None:
        cx, cz = f["at"]
        radius = f["radius"]
        stretch = f.get("stretch", [1, 1])
        wobble = self.noise.fbm(self.x, self.z, radius * 0.7, 4, salt=salt) * f.get("ragged", 0.2) * radius
        distance = np.hypot((self.x - cx) / stretch[0], (self.z - cz) / stretch[1]) + wobble
        t = np.clip(1 - distance / radius, 0, 1)
        flat = f.get("flat", 0.0)
        self.height += sign * f.get("height", f.get("depth", 0)) * smoothstep(0, 1 - flat, t)

    def _basin(self, f: dict, salt: int) -> None:
        self._hill(f, salt, -1.0)

    def _crater(self, f: dict, salt: int) -> None:
        cx, cz = f["at"]
        wobble = self.noise.fbm(self.x, self.z, f["radius"] * 0.8, 4, salt=salt) * f.get("ragged", 0.18) * f["radius"]
        t = (np.hypot(self.x - cx, self.z - cz) + wobble) / f["radius"]
        bowl = -f["depth"] * (1 - smoothstep(0.25, 1.0, t))
        rim = f.get("rim", f["depth"] * 0.25) * np.exp(-(((t - 1.08) / 0.16) ** 2))
        self.height += bowl + rim

    def _plateau(self, f: dict, salt: int) -> None:
        mask = self.area(f.get("area"))
        self.height = self.height * (1 - mask) + f["height"] * mask

    def _profile(self, f: dict, salt: int) -> None:
        """Height as a function of one axis: [[coordinate, height], ...]. For long descents."""
        points = np.asarray(sorted(f["points"]), float)
        axis = self.x if f.get("axis", "z") == "x" else self.z
        curve = np.interp(axis, points[:, 0], points[:, 1])
        self.height += gaussian_filter(curve, f.get("soften", 12.0)) * self.area(f.get("area"))

    def _terraces(self, f: dict, salt: int) -> None:
        mask = self.area(f.get("area"))
        step = f["step"]
        level = self.height / step + self.noise.fbm(self.x, self.z, 40, 3, salt=salt) * 0.35
        base = np.floor(level)
        sharp = f.get("sharp", 0.8)
        stepped = (base + smoothstep(0.5 - (1 - sharp) / 2, 0.5 + (1 - sharp) / 2, level - base)) * step
        self.height = self.height * (1 - mask) + stepped * mask

    def _path(self, f: dict, salt: int) -> None:
        """Grades a walkable way into whatever is there. Later features can still bury it: put paths last."""
        curve = spline(f["points"])
        width, shoulder = f.get("width", 5.0), f.get("shoulder", 14.0)
        ground = gaussian_filter(self.sample(self.height, curve), f.get("smooth", 10.0), mode="nearest")
        # Clamp the grade forwards and backwards so that no step is steeper than asked.
        limit = np.tan(np.radians(f.get("max_grade", 18.0))) * np.linalg.norm(np.diff(curve, axis=0), axis=1).mean()
        up, down = ground.copy(), ground.copy()
        for i in range(1, len(up)):
            up[i] = np.clip(ground[i], up[i - 1] - limit, up[i - 1] + limit)
        for i in range(len(down) - 2, -1, -1):
            down[i] = np.clip(ground[i], down[i + 1] - limit, down[i + 1] + limit)
        graded = gaussian_filter((up + down) / 2, 4.0, mode="nearest")
        distance, along, _ = self.to_curve(curve, width / 2 + shoulder)
        lane = 1 - smoothstep(width / 2, width / 2 + shoulder, distance)
        rough = self.noise.fbm(self.x, self.z, 7, 3, salt=salt) * f.get("rough", 0.12)
        self.height = np.where(distance < 1e5, self.height * (1 - lane) + (graded[along] + rough) * lane, self.height)
        worn = 1 - smoothstep(width * 0.18, width * 0.55, distance + self.noise.fbm(self.x, self.z, 5, 3, salt=salt + 7) * 1.2)
        self.path_mask = np.maximum(self.path_mask, worn * f.get("worn", 1.0))
        self.paths[f["id"]] = {"curve": curve, "width": width, "ground": graded}

    def _measure_paths(self) -> None:
        """Metres from every point to the edge of the nearest path, across the whole region."""
        cells = np.stack([self.x.ravel(), self.z.ravel()], 1)
        for path in self.paths.values():
            distance, _ = cKDTree(path["curve"]).query(cells)
            edge = np.maximum(distance.reshape(self.x.shape) - path["width"] / 2, 0)
            self.path_distance = np.minimum(self.path_distance, edge)

    def _border(self, f: dict) -> None:
        """Lifts the rim so that nobody strolls off the edge; openings are left where paths cross it."""
        self._measure_paths()
        height = f.get("height", 9.0)
        if not height:
            return
        width = f.get("width", 36.0)
        inset = np.minimum(self.size[0] / 2 - np.abs(self.x), self.size[1] / 2 - np.abs(self.z))
        ragged = self.noise.fbm(self.x, self.z, 34, 4, "ridged", salt=777)
        rise = (1 - smoothstep(width * 0.25, width, inset + ragged * width * 0.3)) * (0.75 + 0.35 * ragged)
        gate = smoothstep(6, 26, self.path_distance)
        self.height += rise * height * gate

    # ---- derived maps --------------------------------------------------------------------

    def derive(self) -> None:
        dz, dx = np.gradient(self.height)
        length = np.sqrt(dx**2 + dz**2 + 1)
        self.normal_x, self.normal_z = -dx / length, -dz / length
        self.slope = np.degrees(np.arctan(np.hypot(dx, dz)))
        self.hollow = np.zeros_like(self.height)
        for sigma, weight in ((3, 0.35), (10, 0.35), (32, 0.3)):
            self.hollow += (gaussian_filter(self.height, sigma) - self.height) / sigma * weight
        self.occlusion = np.clip(1 - np.clip(self.hollow, 0, 1) * 2.4, 0.25, 1)

    def mask(self, rule: dict, salt: int) -> np.ndarray:
        """Product of every condition in a surface or scatter rule."""
        m = np.ones_like(self.height)
        if "area" in rule:
            m = m * self.area(rule["area"])
        if "slope" in rule:
            low, high = rule["slope"]
            m = m * smoothstep(low - 3, low + 3, self.slope) if low > 0 else m
            m = m * (1 - smoothstep(high - 4, high + 4, self.slope))
        if "height" in rule:
            low, high = rule["height"]
            m = m * smoothstep(low - 1.5, low + 1.5, self.height) * (1 - smoothstep(high - 1.5, high + 1.5, self.height))
        if "hollow" in rule:
            low, high = rule["hollow"]
            m = m * smoothstep(low, high, self.hollow)
        if "path" in rule:
            low, high = rule["path"]
            if low > 0:
                m = m * smoothstep(low * 0.7, low, self.path_distance)
            m = m * (1 - smoothstep(high * 0.85, high, self.path_distance))
        if "noise" in rule:
            n = rule["noise"]
            field = self.noise.fbm(self.x, self.z, n["scale"], n.get("octaves", 4), salt=salt) * 0.5 + 0.5
            soft = n.get("soft", 0.12)
            m = m * smoothstep(n["over"] - soft, n["over"] + soft, field)
        if "near" in rule:
            n = rule["near"]
            points = np.array([e["at"] for e in self.layout.get(n["what"], []) if e.get("id", "") in n.get("ids", [e.get("id", "")])])
            if len(points):
                d = np.min([np.hypot(self.x - px, self.z - pz) for px, pz in points], axis=0)
                m = m * (1 - smoothstep(n["within"] * n.get("core", 0.3), n["within"], d))
            else:
                m = m * 0
        return np.clip(m, 0, 1)

    def paint(self) -> None:
        shape = self.height.shape
        self.layers = {name: np.zeros(shape, np.float32) for name in ("ash", "sand", "rock", "scree", "moss", "cracked")}
        self.layers[self.layout.get("ground", "ash")] += 1
        self.extras = {"wet": np.zeros(shape, np.float32), "ember": np.zeros(shape, np.float32)}
        for index, rule in enumerate(self.layout.get("surfaces", [])):
            amount = self.mask(rule, 200 + index) * rule.get("amount", 1.0)
            if rule["layer"] in self.extras:
                self.extras[rule["layer"]] = np.maximum(self.extras[rule["layer"]], amount)
                continue
            for name in self.layers:
                self.layers[name] *= 1 - amount
            self.layers[rule["layer"]] += amount

    def surface_index(self) -> np.ndarray:
        """What a foot lands on, one byte per metre: index into LAYERS, matching the shader's steep rule."""
        order = np.stack([self.layers[n] for n in ("ash", "sand", "rock", "scree", "moss", "cracked")])
        index = order.argmax(0).astype(np.uint8)
        index[self.slope > 44] = 2
        return index
