"""Sculpt the Watchers from distance fields (run with a Python that has bpy, for decimation).

Usage: build_watchers.py WORK_DIR [name ...]

Each body is a hill that is also a beast: soft masses melted together, creased where they
meet, draped in folds, and set with boulders "inbred within that monstrous hide". Y up,
facing +Z, origin on the ground, metres. Vertex colour: r occlusion, g quiver weight
(ear only), b tone, a mask of the eyes.
"""
import pathlib
import sys

import bpy
import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from meshkit import Mesh, smooth_normals, surface_nets, unit, write_glb  # noqa: E402


class Field:
    """A signed distance grid that is built up piece by piece."""

    def __init__(self, low, high, step: float, seed: int) -> None:
        self.low, self.step = np.array(low, float), step
        axes = [np.arange(a, b + step, step, dtype=np.float32) for a, b in zip(low, high)]
        self.x, self.y, self.z = np.meshgrid(*axes, indexing="ij", sparse=True)
        self.d = np.full((len(axes[0]), len(axes[1]), len(axes[2])), 1e3, np.float32)
        self.rng = np.random.default_rng(seed)
        self.lattice = self.rng.uniform(-1, 1, (40, 40, 40)).astype(np.float32)

    def noise(self, scale, stretch=(1, 1, 1), offset: float = 0.0) -> np.ndarray:
        """Smooth noise, coarse enough to be made on a small grid and enlarged."""
        from scipy.ndimage import map_coordinates

        shape = self.d.shape
        coarse = 2
        axes = []
        for i, axis in enumerate((self.x, self.y, self.z)):
            line = axis.ravel()[::coarse] / (scale * stretch[i]) + offset * (i + 1) * 3.7
            axes.append(line)
        grid = np.meshgrid(*axes, indexing="ij")
        small = map_coordinates(self.lattice, [np.mod(g, 40) for g in grid], order=1, mode="grid-wrap", output=np.float32)
        big = small
        for axis, length in enumerate(shape):
            # Linear enlargement: blocks would print a weave into the hide.
            left = np.moveaxis(big, axis, 0)
            right = np.concatenate([left[1:], left[-1:]])
            wide = np.empty((len(left) * 2, *left.shape[1:]), np.float32)
            wide[0::2], wide[1::2] = left, (left + right) / 2
            big = np.moveaxis(wide[:length], 0, axis)
        return big

    def ellipsoid(self, centre, radii, turn: float = 0.0, tip: float = 0.0) -> np.ndarray:
        """turn about y, tip about x (degrees)."""
        px, py, pz = self.x - centre[0], self.y - centre[1], self.z - centre[2]
        c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
        px, pz = c * px - s * pz, s * px + c * pz
        c, s = np.cos(np.radians(tip)), np.sin(np.radians(tip))
        py, pz = c * py - s * pz, s * py + c * pz
        k0 = np.sqrt((px / radii[0]) ** 2 + (py / radii[1]) ** 2 + (pz / radii[2]) ** 2)
        k1 = np.sqrt((px / radii[0] ** 2) ** 2 + (py / radii[1] ** 2) ** 2 + (pz / radii[2] ** 2) ** 2)
        return (k0 * (k0 - 1) / np.maximum(k1, 1e-6)).astype(np.float32)

    def add(self, shape: np.ndarray, melt: float) -> None:
        h = np.maximum(melt - np.abs(self.d - shape), 0) / melt
        self.d = np.minimum(self.d, shape) - h * h * melt * 0.25

    def carve(self, shape: np.ndarray, melt: float) -> None:
        h = np.maximum(melt - np.abs(-self.d - shape), 0) / melt
        self.d = -(np.minimum(-self.d, shape) - h * h * melt * 0.25)

    def crease(self, shape: np.ndarray, melt: float, depth: float, width: float) -> None:
        """Joins a mass and leaves a fold of skin along the seam."""
        seam = np.exp(-(((self.d - shape) / width) ** 2)) * np.exp(-((np.minimum(self.d, shape) / (width * 2)) ** 2))
        self.add(shape, melt)
        self.d += seam * depth

    def boulders(self, count: int, small: float, large: float, low_y: float = 5) -> None:
        near = np.argwhere(np.abs(self.d) < self.step)
        spots = near[self.rng.choice(len(near), count * 3)] * self.step + self.low
        spots = spots[spots[:, 1] > low_y][:count]
        for spot in spots:
            size = small * (large / small) ** (self.rng.random() ** 2.2)
            reach = int(size * 2.2 / self.step) + 2
            c = ((spot - self.low) / self.step).astype(int)
            cut = tuple(slice(max(i - reach, 0), i + reach) for i in c)
            squash = self.rng.uniform(0.7, 1.3, 3)
            ball = np.sqrt(
                ((self.x[cut[0]] - spot[0]) * squash[0]) ** 2 + ((self.y[:, cut[1]] - spot[1]) * squash[1]) ** 2
                + ((self.z[:, :, cut[2]] - spot[2]) * squash[2]) ** 2
            ) - size
            d, melt = self.d[cut], size * 0.45
            h = np.maximum(melt - np.abs(d - ball), 0) / melt
            # A moat round each stone, as where skin has grown about it.
            moat = np.exp(-((ball - size * 0.25) ** 2) / (size * 0.3) ** 2) * size * 0.10
            self.d[cut] = np.minimum(d + moat, ball) - h * h * melt * 0.25

    def mesh(self) -> tuple[np.ndarray, np.ndarray]:
        return surface_nets(self.d, self.low, self.step)

    def occlusion(self, points: np.ndarray, normals: np.ndarray, reaches=(6, 16, 40)) -> np.ndarray:
        """Cavities read from the field itself: how much nearer the wall is than it should be."""
        total = np.zeros(len(points))
        for reach in reaches:
            at = ((points + normals * reach - self.low) / self.step).round().astype(int)
            at = np.clip(at, 0, np.array(self.d.shape) - 1)
            total += np.clip(1 - self.d[at[:, 0], at[:, 1], at[:, 2]] / reach, 0, 1)
        return np.clip(1 - total / len(reaches) * 1.25, 0.08, 1)


def drape(f: Field, height: float, amount: float, lap: float) -> None:
    """Old hide: a few great laps that hang over one another, and long creases that gravity has drawn."""
    f.d -= (f.noise(120, offset=0.5) * 13 + f.noise(58, offset=0.9) * 7).astype(np.float32)
    sag = f.noise(150, offset=1.0) * 62 + f.noise(58, offset=2.0) * 26 + f.noise(26, offset=2.6) * 7
    tooth = np.mod((f.y + sag) / lap, 1.0)
    # Thick at the lower lip, cut away sharply beneath it, thinning slowly upwards.
    roll = np.where(tooth < 0.13, tooth / 0.13, (1 - (tooth - 0.13) / 0.87) ** 1.5)
    broken = np.clip(0.55 + 0.9 * f.noise(84, offset=3.0), 0, 1)
    f.d -= ((roll - 0.4) * amount * 1.9 * broken).astype(np.float32)
    hang = 1 - np.abs(f.noise(19, (1, 7.5, 1), 4.0) + 0.4 * f.noise(9, (1, 6, 1), 4.6))
    low = np.clip(1.2 - f.y / height, 0.25, 1)
    f.d += (np.clip(hang - 0.72, 0, 1) / 0.28 * amount * 0.95 * low).astype(np.float32)
    f.d -= f.noise(30, offset=5.0) * amount * 0.5 + f.noise(12, offset=5.5) * amount * 0.34


def roots(f: Field, count: int, reach: float, thick: float, centre=(0, 0, -30), melt: float = 48) -> None:
    """Where the hill goes into the ground: "and might have root within the earth"."""
    for k in range(count):
        angle = 2 * np.pi * (k + f.rng.uniform(-0.3, 0.3)) / count
        out = reach * f.rng.uniform(0.82, 1.08)
        size = thick * f.rng.uniform(0.7, 1.25)
        at = (centre[0] + np.sin(angle) * out, size * 0.1, centre[2] + np.cos(angle) * out)
        f.add(f.ellipsoid(at, (size * 0.85, size * 1.1, size * 2.6), -np.degrees(angle)), melt)


def wrinkle(f: Field, centre, radii, pitch: float, depth: float) -> None:
    """Furrows across a brow: "a vast, wrinkled brow, upon which an whole library had been writ"."""
    px, py, pz = (f.x - centre[0]) / radii[0], (f.y - centre[1]) / radii[1], (f.z - centre[2]) / radii[2]
    inside = np.clip(1.25 - np.sqrt(px**2 + py**2 + pz**2), 0, 1)
    arch = (f.x - centre[0]) ** 2 * 0.0022 + f.noise(38, offset=6.0) * 5
    line = np.abs(np.sin((f.y + arch) * np.pi / pitch))
    f.d += ((1 - line) ** 3 * depth * np.minimum(inside * 2.2, 1)).astype(np.float32)


def north_east(step: float) -> Field:
    """The Crowned Watcher: a hill that listens. Brow like a shelf, and all the face below it dark."""
    f = Field((-300, -14, -320), (300, 262, 330), step, 101)
    f.add(f.ellipsoid((-6, 6, -62), (222, 124, 188)), 1)
    f.add(f.ellipsoid((-26, 92, -74), (146, 92, 128)), 90)
    f.crease(f.ellipsoid((-112, 74, 34), (100, 92, 100), 14), 52, 4, 12)
    f.crease(f.ellipsoid((122, 62, 16), (104, 82, 112), -12), 52, 4, 12)
    f.add(f.ellipsoid((12, 150, 30), (108, 78, 96)), 70)
    f.add(f.ellipsoid((12, 112, 96), (84, 56, 56)), 38)
    f.crease(f.ellipsoid((14, 72, 118), (98, 42, 58)), 34, 6, 8)
    roots(f, 11, 205, 40)
    drape(f, 245, 6.0, 74)
    # The brow comes last, over everything, as if the hide had slid forward for a million years.
    f.add(f.ellipsoid((8, 158, 10), (128, 62, 104)), 70)
    f.add(f.ellipsoid((12, 172, 84), (124, 33, 78), 0, 13), 58)
    f.carve(f.ellipsoid((-32, 128, 142), (36, 17, 30), 10), 18)
    f.carve(f.ellipsoid((58, 126, 140), (33, 15, 30), -10), 18)
    f.d -= f.noise(34, offset=7.0) * 4.5 + f.noise(13, offset=7.7) * 1.8
    wrinkle(f, (12, 178, 104), (138, 44, 84), 14, 8.0)
    f.boulders(420, 1.8, 11.0)
    f.d -= f.noise(8, offset=8.8) * 0.7
    return f


def north_west(step: float) -> Field:
    """All chin: a sea-hollowed cliff that hangs out over the glare of the Red Pit."""
    f = Field((-320, -14, -320), (320, 335, 320), step, 202)
    f.add(f.ellipsoid((0, 30, -120), (235, 168, 182)), 1)
    f.crease(f.ellipsoid((-160, 80, -50), (118, 128, 128), 14), 60, 4, 13)
    f.crease(f.ellipsoid((168, 68, -66), (112, 116, 134), -14), 60, 4, 13)
    f.add(f.ellipsoid((0, 214, -16), (138, 96, 118)), 80)
    f.add(f.ellipsoid((0, 196, 104), (132, 74, 126), 0, -5), 48)
    f.add(f.ellipsoid((4, 158, 196), (108, 46, 70), 0, -10), 40)
    roots(f, 10, 238, 44, (0, 0, -60))
    f.carve(f.ellipsoid((0, 42, 208), (230, 84, 160)), 30)
    drape(f, 320, 7.0, 82)
    f.add(f.ellipsoid((0, 246, 20), (140, 62, 104)), 70)
    f.add(f.ellipsoid((0, 262, 96), (136, 36, 80), 0, 13), 60)
    f.carve(f.ellipsoid((-46, 232, 176), (34, 17, 32), 10), 14)
    f.carve(f.ellipsoid((50, 230, 176), (32, 16, 32), -10), 14)
    f.d -= f.noise(40, offset=7.0) * 5.5 + f.noise(15, offset=7.7) * 2.6
    wrinkle(f, (0, 276, 118), (136, 42, 74), 16, 9.0)
    f.boulders(460, 2.2, 15.0)
    f.d -= f.noise(9, offset=8.8) * 1.3
    return f


def south(step: float) -> Field:
    """The hugest: squat, wide, hunched for a million years over the Glowing Dome."""
    f = Field((-440, -14, -440), (440, 285, 440), step, 303)
    f.add(f.ellipsoid((0, 10, -90), (340, 160, 205)), 1)
    f.crease(f.ellipsoid((-205, 78, -6), (150, 126, 152), 18), 70, 5, 14)
    f.crease(f.ellipsoid((222, 66, -22), (142, 118, 152), -18), 70, 5, 14)
    f.add(f.ellipsoid((0, 158, -30), (184, 84, 122)), 80)
    f.add(f.ellipsoid((0, 148, 84), (140, 78, 104), 0, 8), 60)
    f.crease(f.ellipsoid((0, 92, 128), (148, 48, 84)), 44, 7, 10)
    roots(f, 13, 318, 50, (0, 0, -40))
    drape(f, 270, 7.5, 80)
    f.add(f.ellipsoid((0, 182, 40), (170, 62, 110)), 76)
    f.add(f.ellipsoid((0, 190, 122), (164, 38, 86), 0, 15), 62)
    f.carve(f.ellipsoid((-54, 152, 186), (38, 17, 32), 10), 15)
    f.carve(f.ellipsoid((56, 152, 186), (36, 16, 32), -10), 15)
    f.d -= f.noise(42, offset=7.0) * 5.5 + f.noise(16, offset=7.7) * 2.6
    wrinkle(f, (0, 208, 150), (160, 44, 84), 18, 10.0)
    f.boulders(480, 2.2, 16.0)
    f.d -= f.noise(9, offset=8.8) * 1.3
    return f


def ear() -> Mesh:
    """The bell: a thick-rooted, ribbed ear that grows from the back of the skull and opens south."""
    rings, sides = 52, 88
    s = np.linspace(0, 1, rings)
    knots = np.array([[40, 120, -46], [66, 190, -96], [94, 250, -84], [112, 290, -26], [116, 302, 30]], float)
    t = np.linspace(0, 1, len(knots))
    from scipy.interpolate import CubicSpline

    line = CubicSpline(t, knots)(s)
    tangent = unit(np.gradient(line, axis=0))
    radius = 46 * (1 - s) ** 1.3 + 32 + 82 * np.clip((s - 0.32) / 0.68, 0, 1) ** 1.7
    angle = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    rng = np.random.default_rng(9)
    # A torn rim: slow lobes, then a few deep notches where it has split and healed.
    ragged = sum(np.sin(angle * k + rng.uniform(0, 6)) / k for k in (2, 3, 5, 8, 13)) * 0.07
    for _ in range(6):
        off = np.abs(np.angle(np.exp(1j * (angle - rng.uniform(0, 6.28)))))
        ragged = ragged - np.exp(-((off / rng.uniform(0.06, 0.16)) ** 2)) * rng.uniform(0.06, 0.20)
    mesh = Mesh()
    shells = []
    for inner in (False, True):
        pos, col = [], []
        side = unit(np.cross(tangent[0], [0, 1, 0.2]))
        for i in range(rings):
            side = unit(side - tangent[i] * (side @ tangent[i]))
            up = np.cross(side, tangent[i])
            # Cartilage: uneven ribs that run out to the rim, with slack skin between them.
            bone = np.abs(np.sin(angle * 5.5 + 1.1 * np.sin(angle * 2) + s[i] * 1.8)) ** 5
            slack = 0.05 * np.sin(angle * 23 + s[i] * 9) * (1 - bone)
            rib = 0.10 * bone * (1 - 0.4 * s[i]) + slack * s[i] + 0.035 * np.sin(s[i] * 31 + angle * 2) * (1 - s[i])
            tall = 1 + 0.24 * np.cos(angle - 1.9) + 0.08 * np.cos(2 * (angle - 1.9))
            r = radius[i] * (1 + (-rib if inner else rib) + ragged * s[i] ** 5) * (1 + (tall - 1) * s[i])
            r = r - (np.clip(9 * (1 - s[i]) + 1.6, 1.6, 9) if inner else 0)
            sweep = line[i] + tangent[i] * ((ragged * 0.6 + 0.20 * np.cos(angle - 1.9)) * radius[i] * s[i] ** 4)[:, None]
            pos.append(sweep + (np.cos(angle)[:, None] * side + np.sin(angle)[:, None] * up) * r[:, None])
            dark = np.full(sides, 0.12 + 0.88 * s[i] ** 1.5 if inner else 0.55 + 0.45 * s[i])
            col.append(np.stack([dark, np.full(sides, s[i] ** 2), np.full(sides, 0.6 if inner else 0.4), np.zeros(sides)], 1))
        shells.append((np.concatenate(pos), np.concatenate(col)))
    tri = []
    for i in range(rings - 1):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            tri += [(a, b, a + sides), (b, b + sides, a + sides)]
    tri = np.array(tri)
    for index, (pos, col) in enumerate(shells):
        faces = tri if index == 0 else tri[:, ::-1]
        normals = smooth_normals(pos, faces)
        mid = pos.reshape(rings, sides, 3)[rings // 2]
        outward = ((mid - mid.mean(0)) * normals.reshape(rings, sides, 3)[rings // 2]).sum()
        if (outward < 0) != (index == 1):
            faces, normals = faces[:, ::-1], -normals
        mesh.add(pos, normals, np.zeros((len(pos), 2)), col, faces)
    lip = (rings - 1) * sides
    outer, inside = shells[0], shells[1]
    pos = np.concatenate([outer[0][lip:], inside[0][lip:]])
    faces = []
    for j in range(sides):
        k = (j + 1) % sides
        faces += [(j, k, j + sides), (k, k + sides, j + sides)]
    faces = np.array(faces)
    normals = smooth_normals(pos, faces)
    if (normals @ tangent[-1]).mean() < 0:
        faces, normals = faces[:, ::-1], -normals
    mesh.add(pos, normals, np.zeros((len(pos), 2)), np.concatenate([outer[1][lip:], inside[1][lip:]]), faces)
    return mesh


def decimate(pos: np.ndarray, tri: np.ndarray, budget: int) -> tuple[np.ndarray, np.ndarray]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    data = bpy.data.meshes.new("m")
    data.from_pydata(pos.tolist(), [], tri.tolist())
    obj = bpy.data.objects.new("m", data)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    modifier = obj.modifiers.new("d", "DECIMATE")
    modifier.ratio = budget / len(tri)
    bpy.ops.object.modifier_apply(modifier="d")
    obj.data.calc_loop_triangles()
    out = np.array([v.co[:] for v in obj.data.vertices])
    return out, np.array([t.vertices[:] for t in obj.data.loop_triangles])


def finish(field: Field, budget: int, eyes) -> Mesh:
    pos, tri = field.mesh()
    print("  raw", len(tri), "triangles")
    pos, tri = decimate(pos, tri, budget)
    keep = pos[tri][:, :, 1].max(1) > -8
    tri = tri[keep]
    normals = smooth_normals(pos, tri)
    if (normals[pos[:, 1] > pos[:, 1].max() * 0.95][:, 1]).mean() < 0:
        tri, normals = tri[:, ::-1], -normals
    shade = field.occlusion(pos, normals)
    tone = np.random.default_rng(3).random(len(pos))
    look = np.zeros(len(pos))
    for centre, size in eyes:
        look = np.maximum(look, np.clip(1.3 - np.linalg.norm(pos - centre, axis=1) / size, 0, 1))
    mesh = Mesh()
    mesh.add(pos, normals, np.zeros((len(pos), 2)), np.stack([shade, np.zeros(len(pos)), tone, look], 1), tri)
    return mesh


def main() -> None:
    work = pathlib.Path(sys.argv[1])
    only = sys.argv[2:]
    kinds = {
        "watcher_ne": lambda: finish(north_east(2.6), 62000, [((-32, 128, 122), 28), ((58, 126, 120), 28)]),
        "watcher_nw": lambda: finish(north_west(3.4), 42000, [((-46, 232, 156), 28), ((50, 230, 156), 28)]),
        "watcher_s": lambda: finish(south(3.8), 42000, [((-54, 152, 166), 30), ((56, 152, 166), 30)]),
        "watcher_ne_ear": ear,
    }
    for name, make in kinds.items():
        if only and name not in only:
            continue
        mesh = make()
        write_glb(work / f"{name}.glb", mesh.arrays(), name)
        print(f"{name}: {mesh.triangles} triangles")


if __name__ == "__main__":
    main()
