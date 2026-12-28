"""A shaded map of the bake for the level designer: ground, scatter, ways, markers and what blocks the walk."""
import cv2
import numpy as np

COLOURS = {
    "ash": (128, 127, 124), "sand": (112, 102, 90), "rock": (74, 76, 82), "scree": (92, 86, 80),
    "moss": (82, 98, 74), "cracked": (104, 78, 64),
}


def draw(land, scatter, report: dict, target) -> None:
    canvas = sum(land.layers[n][..., None] * np.array(c, np.float32) for n, c in COLOURS.items())
    light = np.array([-0.55, 0.62, -0.55])
    ny = np.sqrt(np.clip(1 - land.normal_x**2 - land.normal_z**2, 0, 1))
    shade = np.clip(land.normal_x * light[0] + ny * light[1] + land.normal_z * light[2], 0, 1)
    canvas = canvas * (0.25 + 1.5 * shade[..., None]) * land.occlusion[..., None]
    ember, wet = land.extras["ember"][..., None], land.extras["wet"][..., None]
    canvas = canvas * (1 - ember * 0.7) + np.array([255, 96, 30]) * ember * 0.7
    canvas = canvas * (1 - wet * 0.5) + np.array([40, 70, 110]) * wet * 0.5
    canvas[report["blocked"]] *= 0.55
    if "reachable" in report:
        lost = ~report["blocked"] & ~report["reachable"]
        canvas[lost] = canvas[lost] * 0.5 + np.array([120, 0, 90]) * 0.5
    canvas = np.clip(canvas, 0, 255).astype(np.uint8)[..., ::-1].copy()
    zoom = max(1, 1400 // max(canvas.shape[:2]))
    canvas = cv2.resize(canvas, None, fx=zoom, fy=zoom, interpolation=cv2.INTER_LINEAR)
    half = np.array(land.size) / 2

    def pixel(at):
        return int((at[0] + half[0]) * zoom), int((at[1] + half[1]) * zoom)

    low, high = land.height.min(), land.height.max()
    step = max(2, round((high - low) / 14))
    big = cv2.resize(land.height, (canvas.shape[1], canvas.shape[0]))
    for level in np.arange(np.ceil(low / step) * step, high, step):
        lines, _ = cv2.findContours((big > level).astype(np.uint8), cv2.RETR_LIST, cv2.CHAIN_APPROX_SIMPLE)
        cv2.polylines(canvas, lines, True, (40, 40, 40), 1)
    for name, rows in scatter.placed.items():
        colour = (60, 150, 60) if "moss" in name else (30, 30, 30) if scatter.kit["items"][name].get("solid") else None
        if colour is None:
            continue
        for row in np.concatenate(rows):
            r = max(int(scatter.kit["items"][name]["radius"] * row[7] * zoom), 1)
            cv2.circle(canvas, pixel((row[0], row[2])), r, colour, -1, cv2.LINE_AA)
    if len(report["route"]):
        cv2.polylines(canvas, [np.array([pixel(p) for p in report["route"]], np.int32)], False, (80, 220, 255), 2, cv2.LINE_AA)
    for hole in land.layout.get("fire_holes", []):
        cv2.circle(canvas, pixel(hole["at"]), 5 * zoom, (40, 90, 255), 2, cv2.LINE_AA)
    for kind, colour in (("markers", (255, 255, 255)), ("set_pieces", (255, 200, 80)), ("fire_holes", (40, 90, 255))):
        for entry in land.layout.get(kind, []):
            spot = pixel(entry["at"])
            cv2.circle(canvas, spot, 3, colour, -1, cv2.LINE_AA)
            text = entry.get("id") or entry.get("scene", "").split("/")[-1]
            cv2.putText(canvas, text, (spot[0] + 6, spot[1] + 4), cv2.FONT_HERSHEY_SIMPLEX, 0.42, (0, 0, 0), 3, cv2.LINE_AA)
            cv2.putText(canvas, text, (spot[0] + 6, spot[1] + 4), cv2.FONT_HERSHEY_SIMPLEX, 0.42, colour, 1, cv2.LINE_AA)
    cv2.imwrite(str(target), canvas)
