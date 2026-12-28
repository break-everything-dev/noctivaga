"""Proves that a man can get from the start to the finish, and says how long it takes."""
import numpy as np
from scipy.ndimage import binary_dilation, label
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra

MAX_SLOPE = 38.0
BODY = 0.5
WALK, JOG = 2.2, 4.2


def blocked_map(land, solid: np.ndarray, max_slope: float = MAX_SLOPE, body: float = BODY) -> np.ndarray:
    blocked = land.slope >= max_slope
    half = np.array(land.size) / 2
    for x, z, r in solid:
        reach = r * 0.8 + body
        i0, i1 = max(int(x - reach + half[0]), 0), int(x + reach + half[0]) + 2
        j0, j1 = max(int(z - reach + half[1]), 0), int(z + reach + half[1]) + 2
        near = np.hypot(land.x[j0:j1, i0:i1] - x, land.z[j0:j1, i0:i1] - z) < reach
        blocked[j0:j1, i0:i1] |= near
    blocked[:2], blocked[-2:], blocked[:, :2], blocked[:, -2:] = True, True, True, True
    return blocked


def places(layout: dict) -> dict[str, tuple[float, float]]:
    found = {m["id"]: m["at"] for m in layout.get("markers", [])}
    found |= {f["id"]: f["at"] for f in layout.get("fire_holes", []) if "id" in f}
    return found


def check(land, solid: np.ndarray) -> dict:
    layout = land.layout
    report = {"ok": True, "problems": [], "legs": [], "blocked": blocked_map(land, solid), "route": []}
    spots = places(layout)
    order = [n for n in [layout.get("start"), *layout.get("through", []), layout.get("finish")] if n]
    if not order:
        return report
    free = ~report["blocked"]
    regions, _ = label(free, np.ones((3, 3)))
    half = np.array(land.size) / 2

    def cell(at):
        return int(round(at[1] + half[1])), int(round(at[0] + half[0]))

    home = regions[cell(spots[order[0]])]
    if home == 0:
        report["problems"].append(f"the start {order[0]!r} stands on ground that is too steep or blocked")
    report["reachable"] = regions == home
    for name, at in spots.items():
        j, i = cell(at)
        near = regions[max(j - 2, 0) : j + 3, max(i - 2, 0) : i + 3]
        if home and home not in near:
            level = "problems" if name in order else "notes"
            report.setdefault(level, []).append(f"{name!r} at {list(at)} cannot be reached on foot from {order[0]!r}")
    if not report["problems"]:
        report["route"], report["legs"] = _route(land, free, order, spots)
    report["ok"] = not report["problems"]
    return report


def _route(land, free, order, spots):
    """Cheapest walk on a 2 m grid; climbing costs more, so the line is close to what a player does."""
    step = 2
    shut = binary_dilation(~free, iterations=1)[::step, ::step]
    height, penalty = land.height[::step, ::step], 1 + np.minimum(land.path_distance[::step, ::step], 30) * 0.05
    rows, cols = shut.shape
    ids = np.arange(rows * cols).reshape(rows, cols)
    src, dst, cost = [], [], []
    for dj, di in ((0, 1), (1, 0), (1, 1), (1, -1)):
        a = (slice(0, rows - dj), slice(max(-di, 0), cols - max(di, 0)))
        b = (slice(dj, rows), slice(max(di, 0), cols - max(-di, 0)))
        ok = ~shut[a] & ~shut[b]
        flat = step * np.hypot(di, dj)
        climb = np.abs(height[a] - height[b])
        price = (np.hypot(flat, climb) + climb * 2.0) * (penalty[a] + penalty[b]) / 2
        src += [ids[a][ok], ids[b][ok]]
        dst += [ids[b][ok], ids[a][ok]]
        cost += [price[ok], price[ok]]
    graph = coo_matrix((np.concatenate(cost), (np.concatenate(src), np.concatenate(dst))), (ids.size, ids.size)).tocsr()
    half = np.array(land.size) / 2
    open_cells = np.argwhere(~shut)

    def node(at):
        want = np.array([(at[1] + half[1]) / step, (at[0] + half[0]) / step])
        j, i = open_cells[np.argmin(((open_cells - want) ** 2).sum(1))]
        return ids[j, i]

    route, legs = [], []
    for a, b in zip(order, order[1:]):
        start, end = node(spots[a]), node(spots[b])
        _, before = dijkstra(graph, indices=start, return_predecessors=True)
        trail, at = [], end
        while at >= 0 and at != start:
            trail.append(at)
            at = before[at]
        trail = np.array([start, *trail[::-1]])
        points = np.stack([(trail % cols) * step - half[0], (trail // cols) * step - half[1]], 1).astype(float)
        high = land.sample(land.height, points)
        metres = float(np.hypot(np.linalg.norm(np.diff(points, axis=0), axis=1), np.diff(high)).sum())
        legs.append({"from": a, "to": b, "metres": round(metres), "walk_s": round(metres / WALK), "jog_s": round(metres / JOG)})
        route += points.tolist()
    return route, legs
