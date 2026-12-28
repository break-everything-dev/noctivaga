"""The land beyond the region: one mesh of widening square rings, seamless with the region's own rim."""
import numpy as np

from .noise import smoothstep


def build(land, spec: dict) -> dict:
    """Returns vertex arrays for a low, wide mesh reaching `reach` metres out."""
    reach = spec.get("reach", 5000.0)
    amp, scale = spec.get("amp", 60.0), spec.get("scale", 900.0)
    half_x, half_z = land.size[0] / 2, land.size[1] / 2
    step = 8
    top = [(x, -half_z) for x in np.arange(-half_x, half_x, step)]
    right = [(half_x, z) for z in np.arange(-half_z, half_z, step)]
    rim = np.array(top + right + [(-x, -z) for x, z in top] + [(-x, -z) for x, z in right], float)
    rim_height = land.sample(land.height, rim)
    rings = spec.get("rings", 34)
    offsets = reach * (np.linspace(0, 1, rings + 1) ** 2.4)
    outward = rim / np.maximum(np.abs(rim / [half_x, half_z]).max(1, keepdims=True), 1e-6)
    direction = rim / np.linalg.norm(rim, axis=1, keepdims=True)
    pos, tri, dark = [], [], []
    count = len(rim)
    sides = spec.get("sides", {})
    for k, offset in enumerate(offsets):
        ring = outward + direction * offset
        away = smoothstep(0, 260, offset)
        # Long smooth swells, not alps: the strangeness of this land is that it is almost flat.
        n = land.noise.fbm(ring[:, 0], ring[:, 1], scale, 2, salt=900) * 0.55
        n += land.noise.fbm(ring[:, 0], ring[:, 1], scale * 2.6, 2, salt=901) * 0.75
        height = rim_height * (1 - away) + (spec.get("height", 0.0) + n * amp * smoothstep(0, reach * 0.35, offset)) * away
        # Each side of the world can fall away or rise: {"north": -300} for the Mighty Slope.
        bearing = {"north": -direction[:, 1], "south": direction[:, 1], "east": direction[:, 0], "west": -direction[:, 0]}
        for side, rise in sides.items():
            height += rise * smoothstep(0.35, 0.95, bearing[side]) * smoothstep(0, reach * 0.6, offset)
        pos.append(np.column_stack([ring[:, 0], height, ring[:, 1]]))
        dark.append(np.full(count, away))
        if k:
            a = np.arange(count) + (k - 1) * count
            b = (np.arange(count) + 1) % count + (k - 1) * count
            tri += [np.column_stack([a, b, a + count]), np.column_stack([b, b + count, a + count])]
    points = np.concatenate(pos)
    return {
        "teeth": _teeth(land, spec.get("teeth"), points),
        "pos": points.astype(np.float32),
        "tri": np.concatenate(tri).astype(np.int32),
        "away": np.concatenate(dark).astype(np.float32),
    }


def _teeth(land, spec: dict | None, points: np.ndarray) -> np.ndarray:
    """Stands of black fangs far out, in the scatter row format: what gives the horizon its shapes."""
    if not spec:
        return np.zeros((0, 9), np.float32)
    rng = np.random.default_rng([land.layout["seed"], 77])
    low, high = spec.get("distance", [500, 4200])
    rows = []
    for _ in range(spec.get("stands", 14)):
        bearing = rng.uniform(0, 2 * np.pi)
        out = low + (high - low) * rng.random() ** 1.3
        heart = np.array([np.sin(bearing), -np.cos(bearing)]) * out
        grow = 0.35 + 0.65 * (out - low) / (high - low)
        across = np.array([heart[1], -heart[0]]) / out
        for _ in range(rng.integers(4, 13)):
            at = heart + across * rng.normal(0, 90 + out * 0.10) + heart / out * rng.normal(0, 60)
            ground = points[np.argmin(((points[:, [0, 2]] - at) ** 2).sum(1)), 1]
            scale = rng.uniform(*spec.get("scale", [2.0, 9.0])) * grow
            rows.append([at[0], ground - scale * 1.5, at[1], rng.normal(0, 0.10), 1, rng.normal(0, 0.10), rng.uniform(0, 6.28), scale, rng.random()])
    return np.array(rows, np.float32)
