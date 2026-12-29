"""Texture painting in texel space.

Every texel learns where it is on the rest-pose body, which way it faces and
which part it belongs to. Surface shaders (numpy functions) then return height,
colour, roughness, metalness and glow, helped by baked occlusion and edge maps.
"""

from __future__ import annotations

import re
from pathlib import Path

import bpy
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, zoom

from . import quat
from .noise import fbm, smoothstep
from .scene import select_only


class Texels:
    """The flat list of covered texels of one atlas, with interpolated surface data."""

    def __init__(self, model, size):
        self.model, self.size = model, size
        tri_id, bary = rasterize(model.uv, model.f, self._own(model), size)
        self.mask = tri_id >= 0
        self.where = np.nonzero(self.mask)
        ids = tri_id[self.mask]
        w = bary[self.mask]
        corner = model.f[ids]
        mix = lambda values: np.einsum("ij,ijk->ik", w, values[corner])
        self.p, self.n = mix(model.v), quat.normalize(mix(model.n))
        self.t, self.st = mix(model.t[:, :3]), mix(model.st)
        self.sign = model.t[corner[:, 0], 3]
        self.part = model.tri_part[ids]
        self.t = quat.normalize(self.t - self.n * np.sum(self.t * self.n, 1, keepdims=True))
        self._sculpt_normals()

    @staticmethod
    def _own(model):
        return np.array([p.mirror_of is None for p in model.parts])[model.tri_part]

    def _sculpt_normals(self):
        """Replace interpolated normals by the exact gradient of the sculpture."""
        for i, part in enumerate(self.model.parts):
            pick = np.nonzero(self.part == i)[0]
            if not len(pick):
                continue
            if "drape" in part.data:
                sheet = pick[self.st[pick, 2] < 1.5]
                n = part.data["drape"].normal(self.st[sheet, 0], self.st[sheet, 1])
                n *= np.where((self.st[sheet, 2] > .5) ^ part.data["flip"], -1, 1)[:, None]
                self.n[sheet] = np.where(np.sum(n * self.n[sheet], 1, keepdims=True) > 0, n, self.n[sheet])
            if part.form is None:
                continue
            normal = self._half_sampled(pick, part.form) if self.size >= 2048 and part.density < 2 else part.form.refine(self.p[pick])[1]
            # Thin features can project onto the far side; keep the mesh normal there.
            ok = np.sum(normal * self.n[pick], 1) > 0.15
            self.n[pick[ok]] = normal[ok]
        self.base_n = quat.normalize(self.n)

    def _half_sampled(self, pick, form):
        """Normals from every other row and column, filled in between: a quarter of the work."""
        row, col = self.where[0][pick], self.where[1][pick]
        every = (row % 2 == 0) & (col % 2 == 0)
        half = self.size // 2
        grid, known = np.zeros((half, half, 3), np.float32), np.zeros((half, half), np.float32)
        grid[row[every] // 2, col[every] // 2] = form.refine(self.p[pick[every]])[1]
        known[row[every] // 2, col[every] // 2] = 1
        at = np.stack([row / 2, col / 2])
        weight = map_coordinates(known, at, order=1)
        out = np.stack([map_coordinates(grid[..., k], at, order=1) for k in range(3)], 1) / np.maximum(weight, 1e-3)[:, None]
        lost = weight < 0.2
        if lost.any():
            out[lost] = form.refine(self.p[pick[lost]])[1]
        return quat.normalize(out)

    def image(self, values, fill=0.0):
        values = np.asarray(values, np.float32)
        out = np.full((self.size, self.size) + values.shape[1:], fill, np.float32)
        out[self.where] = values
        return out

    def read(self, image):
        return image[self.where]

    def gradient_normal(self, height):
        """Tilt the surface normals by a height field in metres."""
        h, p = self.image(height), self.image(self.p)
        part = np.full((self.size, self.size), -1)
        part[self.where] = self.part
        slopes, spans = [], []
        for axis in (1, 0):
            ahead, behind = np.roll(h, -1, axis), np.roll(h, 1, axis)
            pa, pb = np.roll(p, -1, axis), np.roll(p, 1, axis)
            step = np.linalg.norm(pa - p, axis=-1), np.linalg.norm(p - pb, axis=-1)
            near = 0.02
            fa = (np.roll(part, -1, axis) == part) & (step[0] < near)
            fb = (np.roll(part, 1, axis) == part) & (step[1] < near)
            dh = np.where(fa, ahead - h, 0) + np.where(fb, h - behind, 0)
            dp = np.where(fa[..., None], pa - p, 0) + np.where(fb[..., None], p - pb, 0)
            slopes.append(self.read(dh))
            spans.append(self.read(dp))
        a, b = (np.asarray(s, float) for s in spans)
        aa, bb, ab = np.sum(a * a, 1), np.sum(b * b, 1), np.sum(a * b, 1)
        det = np.maximum(aa * bb - ab * ab, 1e-16)
        ca, cb = (slopes[0] * bb - slopes[1] * ab) / det, (slopes[1] * aa - slopes[0] * ab) / det
        g = a * ca[:, None] + b * cb[:, None]
        size = np.linalg.norm(g, axis=1, keepdims=True)
        g *= np.minimum(1, 1.6 / np.maximum(size, 1e-9))
        self.n = quat.normalize(self.base_n - g)

    def encode_normal(self):
        """Tangent-space normal map against the exported vertex basis (not the sculpt's)."""
        model = self.model
        tri_id, bary = self._vertex_basis()
        corner = model.f[tri_id]
        mix = lambda values: np.einsum("ij,ijk->ik", bary, values[corner])
        n, t = quat.normalize(mix(model.n)), mix(model.t[:, :3])
        b = np.cross(n, t) * self.sign[:, None]
        # Invert the interpolated, not quite orthogonal, basis the way the engine applies it.
        x = np.sum(self.n * t, 1) / np.maximum(np.sum(t * t, 1), 1e-9)
        y = np.sum(self.n * b, 1) / np.maximum(np.sum(b * b, 1), 1e-9)
        z = np.maximum(np.sum(self.n * n, 1), 0.05)
        return quat.normalize(np.stack([x, y, z], 1)) * 0.5 + 0.5

    def _vertex_basis(self):
        tri_id, bary = rasterize(self.model.uv, self.model.f, self._own(self.model), self.size)
        return tri_id[self.mask], bary[self.mask]


def rasterize(uv, faces, own, size):
    """Triangle id and barycentrics per texel (vectorised by triangle size)."""
    tri_id = np.full((size, size), -1, np.int32)
    bary = np.zeros((size, size, 3), np.float32)
    ids = np.nonzero(own)[0]
    c = uv[faces[ids]] * size - 0.5
    lo = np.floor(c.min(1)).astype(int)
    hi = np.ceil(c.max(1)).astype(int) + 1
    span = (hi - lo).max(1)
    area = (c[:, 1, 0] - c[:, 0, 0]) * (c[:, 2, 1] - c[:, 0, 1]) - (c[:, 1, 1] - c[:, 0, 1]) * (c[:, 2, 0] - c[:, 0, 0])
    good = np.abs(area) > 1e-9
    edges = [0, 4, 8, 16, 32, 64, 128, 256, size + 2]
    for low, high in zip(edges[:-1], edges[1:]):
        pick = np.nonzero(good & (span > low) & (span <= high))[0]
        step = max(1, 4_000_000 // (high * high))
        oy, ox = np.mgrid[0:high, 0:high]
        for k in range(0, len(pick), step):
            j = pick[k:k + step]
            x = lo[j, 0][:, None, None] + ox
            y = lo[j, 1][:, None, None] + oy
            a, b, d = (c[j, q][:, None, None] for q in range(3))
            inv = 1 / area[j][:, None, None]
            w1 = ((x - a[..., 0]) * (d[..., 1] - a[..., 1]) - (y - a[..., 1]) * (d[..., 0] - a[..., 0])) * inv
            w2 = ((b[..., 0] - a[..., 0]) * (y - a[..., 1]) - (b[..., 1] - a[..., 1]) * (x - a[..., 0])) * inv
            w0 = 1 - w1 - w2
            inside = (np.minimum(np.minimum(w0, w1), w2) > -1e-4) & (x >= 0) & (y >= 0) & (x < size) & (y < size)
            q, r, s = np.nonzero(inside)
            yy, xx = y[q, r, s], x[q, r, s]
            tri_id[yy, xx] = ids[j[q]]
            bary[yy, xx] = np.stack([w0[q, r, s], w1[q, r, s], w2[q, r, s]], 1)
    return tri_id, bary


def bake_occlusion(model, size=1024, samples=24, reach=0.35, edge=0.006, cavity=0.02, ground=False, verts=None):
    """Cycles bake of (wide occlusion, convex edges, tight cavities), each 0..1.

    verts: another pose to bake in, for example with the arms down under a cloak.
    """
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    own = Texels._own(model)
    points = model.v if verts is None else verts
    objects = []
    for tag, pick in (("bake", own), ("twins", ~own)):
        if not pick.any():
            continue
        faces = model.f[pick]
        data = bpy.data.meshes.new(tag)
        data.vertices.add(len(model.v))
        data.vertices.foreach_set("co", points.astype(np.float32).ravel())
        data.loops.add(faces.size)
        data.loops.foreach_set("vertex_index", faces.astype(np.int32).ravel())
        data.polygons.add(len(faces))
        data.polygons.foreach_set("loop_start", np.arange(len(faces), dtype=np.int32) * 3)
        data.update(calc_edges=True)
        data.polygons.foreach_set("use_smooth", np.ones(len(faces), bool))
        layer = data.uv_layers.new(name="UVMap")
        uv = model.uv[faces].copy()
        uv[..., 1] = 1 - uv[..., 1]
        layer.data.foreach_set("uv", uv.astype(np.float32).ravel())
        obj = bpy.data.objects.new(tag, data)
        scene.collection.objects.link(obj)
        objects.append(obj)
    if ground:
        bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0), rotation=(np.pi / 2, 0, 0))
        objects.append(bpy.context.object)
    mat = bpy.data.materials.new("occlusion")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    mixer, emit, out = nodes.new("ShaderNodeCombineColor"), nodes.new("ShaderNodeEmission"), nodes.new("ShaderNodeOutputMaterial")
    for slot, (distance, inside) in enumerate(((reach, False), (edge, True), (cavity, False))):
        ao = nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples, ao.inside = 4, inside
        ao.inputs["Distance"].default_value = distance
        links.new(ao.outputs["AO"], mixer.inputs[slot])
    links.new(mixer.outputs[0], emit.inputs[0])
    links.new(emit.outputs[0], out.inputs[0])
    image = bpy.data.images.new("occlusion", size, size, float_buffer=True)
    target = nodes.new("ShaderNodeTexImage")
    target.image = image
    nodes.active = target
    for obj in objects:
        obj.data.materials.clear()
        obj.data.materials.append(mat)
    select_only(objects[0])
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    bpy.ops.object.bake(type="EMIT", margin=4)
    pixels = np.empty(size * size * 4, np.float32)
    image.pixels.foreach_get(pixels)
    for obj in objects:
        bpy.data.objects.remove(obj)
    bpy.data.images.remove(image)
    bpy.data.materials.remove(mat)
    return pixels.reshape(size, size, 4)[::-1, :, :3].copy()


class Surface:
    """What a shader sees: the texels of one part, and what it must fill in."""

    def __init__(self, texels, pick, maps, part):
        self.p, self.n, self.st = texels.p[pick], texels.base_n[pick], texels.st[pick]
        self.ao, self.edge, self.cavity = maps[pick, 0], maps[pick, 1], maps[pick, 2]
        self.part, self.name, self.data = part, part.name, part.data
        n = len(pick)
        self.height = np.zeros(n)
        self.color = np.full((n, 3), 0.5)
        self.rough, self.metal = np.full(n, 0.7), np.zeros(n)
        self.glow = np.zeros((n, 3))
        self.occlusion = np.ones(n)


def paint(model, shaders, size=2048, bake_size=1024, samples=12, **bake):
    """Run every part's shader. shaders: {paint name: function(Surface)}. Returns float images."""
    from .pipeline import lap

    texels = Texels(model, size)
    lap("texels")
    raw = bake_occlusion(model, bake_size, samples, **bake)
    lap("occlusion")
    raw = np.stack([gaussian_filter(raw[..., k], 0.7) for k in range(3)], -1)
    if bake_size != size:
        raw = zoom(raw, (size / bake_size, size / bake_size, 1), order=1)
    maps = texels.read(raw).astype(float)
    # A flat surface reads 1 on every channel; turn edges and cavities into 0..1 masks.
    maps[:, 1] = smoothstep(0.06, 0.55, 1 - maps[:, 1])
    maps[:, 2] = smoothstep(0.08, 0.75, 1 - maps[:, 2])
    n = len(texels.p)
    height, color = np.zeros(n), np.zeros((n, 3))
    rough, metal, glow, ao = np.zeros(n), np.zeros(n), np.zeros((n, 3)), np.zeros(n)
    surfaces = []
    for i, part in enumerate(model.parts):
        pick = np.nonzero(texels.part == i)[0]
        if not len(pick):
            continue
        s = Surface(texels, pick, maps, part)
        try:
            shaders[part.paint](s)
        except Exception as error:  # keep the long bake; the part shows up grey
            print(f"[art] shader for {part.name} failed: {error!r}", flush=True)
        surfaces.append((pick, s))
        height[pick], color[pick], rough[pick], metal[pick] = s.height, s.color, s.rough, s.metal
        glow[pick] = s.glow
        ao[pick] = np.clip(s.ao, 0, 1) * s.occlusion
    texels.gradient_normal(height)
    images = {
        "albedo": texels.image(np.clip(color, 0, 1)),
        "normal": texels.image(texels.encode_normal(), 0.5),
        "orm": texels.image(np.stack([ao, np.clip(rough, 0.04, 1), np.clip(metal, 0, 1)], 1)),
        "emission": texels.image(np.clip(glow, 0, 1)),
    }
    return {k: spread(v, texels.mask) for k, v in images.items()}


def spread(image, mask):
    """Fill empty texels from the nearest covered one so that mipmaps do not bleed."""
    _, index = distance_transform_edt(~mask, return_indices=True)
    return image[tuple(index)]


def to_srgb(x):
    x = np.clip(x, 0, 1)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - 0.055)


def save(images, folder, prefix, sizes=None, quality=92):
    """Write webp files and return {slot: file name}. Colours are given linear."""
    from PIL import Image

    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    names, rng = {}, np.random.default_rng(7)
    for slot, data in images.items():
        if slot == "emission" and data.max() <= 0:
            continue
        data = to_srgb(data) if slot in ("albedo", "emission") else data
        # Half a step of noise hides banding in the dark albedos.
        dither = (rng.random(data.shape[:2])[..., None] - 0.5) / 255 if slot == "albedo" else 0
        pixels = (np.clip(data + dither, 0, 1) * 255 + 0.5).astype(np.uint8)
        picture = Image.fromarray(pixels)
        target = (sizes or {}).get(slot)
        if target and target != picture.width:
            picture = picture.resize((target, target), Image.LANCZOS)
        name = f"{prefix}_{slot}.webp"
        picture.save(folder / name, quality=quality if slot != "normal" else 94, method=5)
        names[slot] = name
        import_settings(folder / f"{name}.import", slot == "normal")
    return names


def import_settings(path, normal=False):
    """Ask Godot for GPU compression and mipmaps, which it would otherwise only guess in the editor."""
    wanted = {"compress/mode": "2", "mipmaps/generate": "true", "compress/normal_map": "1" if normal else "2",
              "detect_3d/compress_to": "0"}
    if not path.exists():
        lines = ['[remap]', '', 'importer="texture"', 'type="CompressedTexture2D"', '', '[params]', '']
        path.write_text("\n".join(lines + [f"{k}={v}" for k, v in wanted.items()]) + "\n")
        return
    text = path.read_text()
    for key, value in wanted.items():
        text = re.sub(rf"^{key}=.*$", f"{key}={value}", text, flags=re.M)
    path.write_text(text)


# -- shared surface recipes -----------------------------------------------

def beads(s, inset=0.006, width=0.0035, height=0.0016, sides=(1, 1, 1, 1)):
    """A raised line that follows the outline of a plate. sides: left, right, bottom, top."""
    out = np.zeros(len(s.st))
    face = s.st[:, 0] >= 0
    gaps = (s.st[:, 0], s.st[:, 2] - s.st[:, 0], s.st[:, 1], s.st[:, 3] - s.st[:, 1])
    for on, d in zip(sides, gaps):
        if on:
            out = np.maximum(out, np.exp(-((d - inset) / width) ** 2 * 2))
    return out * height * face


def groove(d, width):
    """1 in the middle of a line, 0 beyond `width`; d is the distance to the line."""
    return 1 - smoothstep(0, width, np.abs(d))


def mix(a, b, w):
    """Blend scalars or colours by per-texel weights."""
    a, b, w = np.asarray(a, float), np.asarray(b, float), np.asarray(w, float)
    colours = w.ndim == 1 and 3 in (a.shape[-1:] + b.shape[-1:]) and len(w) != 3
    w = w[:, None] if colours else w
    return a * (1 - w) + b * w


def metal(s, base=(0.23, 0.24, 0.255), bright=(0.52, 0.53, 0.54), rough=0.42, wear=1.0, dirt=1.0, hammer=1.0, seed=0):
    """Grey Redoubt metal: hammered, scratched, worn bright on the edges, sooty in the hollows."""
    p = s.p
    large, small = fbm(p, 0.16, 4, seed=seed), fbm(p, 0.012, 3, seed=seed + 5)
    s.height += hammer * 0.0007 * fbm(p, 0.03, 2, seed=seed + 9) + 0.00008 * small
    # Scratches: noise stretched along two directions.
    lean = np.stack([p @ (0.8, 0.6, 0.1), (p @ (-0.6, 0.8, 0)) * 14, (p @ (0, 0.1, 1.0)) * 14], -1)
    cross = np.stack([(p @ (0.5, -0.8, 0.3)) * 14, p @ (0.8, 0.5, 0), (p @ (0.1, 0.2, 1)) * 14], -1)
    marks = smoothstep(0.42, 0.7, fbm(lean, 0.05, 3, seed=seed + 2)) + smoothstep(0.45, 0.7, fbm(cross, 0.05, 3, seed=seed + 3))
    s.height -= 0.00018 * marks
    worn = np.clip(s.edge * (0.75 + 0.7 * large + 0.5 * small) * 1.5 * wear, 0, 1)
    soot = np.clip(s.cavity * 1.1 + 0.55 * smoothstep(-0.05, 0.6, large) * (1 - s.ao * 0.5), 0, 1) * dirt
    color = np.asarray(base) * (1 + 0.22 * large + 0.12 * small)[:, None]
    color = mix(color, bright, np.clip(worn + 0.14 * marks, 0, 1))
    color = mix(color, (0.035, 0.032, 0.03), 0.8 * soot * (1 - worn))
    s.color = color
    s.rough = np.clip(rough + 0.13 * large + 0.09 * small - 0.14 * worn + 0.4 * soot - 0.08 * marks, 0.12, 0.95)
    s.metal = np.clip(1.0 - 0.65 * soot * (1 - worn), 0, 1)
    return worn, soot


def cloth(s, base=(0.05, 0.052, 0.058), weave=0.0011, seed=0, coarse=1.0, wear=1.0, faded=(0.11, 0.105, 0.1)):
    """Heavy woven cloth: thread relief, fuzz, faded high spots."""
    p = s.p
    u, v = (s.st[:, 0], s.st[:, 1]) if s.part.st is not None else (p @ (0.7, 0.0, 0.7), p[:, 1])
    a, b = np.sin(u * 2 * np.pi / weave), np.sin(v * 2 * np.pi / weave)
    large, small = fbm(p, 0.12, 4, seed=seed), fbm(p, 0.006, 2, seed=seed + 4)
    s.height += coarse * (0.00012 * a * b + 0.00022 * small + 0.0008 * fbm(p, 0.035, 2, seed=seed + 8))
    high = np.clip(s.edge * 1.2 * wear + 0.25 * smoothstep(0.1, 0.7, large), 0, 1)
    color = mix(np.broadcast_to(base, (len(p), 3)) * (1 + 0.35 * large + 0.35 * small)[:, None], faded, 0.7 * high)
    s.color = color * (1 - 0.55 * s.cavity)[:, None]
    s.rough = np.clip(0.88 + 0.08 * small, 0.6, 1)
    s.metal = np.zeros(len(p))
    return large, small


def linen(s, base, faded, seed=0, thread=.0030):
    """Thin white cloth: even in tone, with the fine uneven threads of warp and weft."""
    p = s.p
    u, v = (s.st[:, 0], s.st[:, 1]) if s.part.st is not None else (p[:, 0] + p[:, 2], p[:, 1])
    still = np.zeros(len(p))
    warp = fbm(np.stack([u, .05 * v, still], 1), thread, 2, seed=seed)
    weft = fbm(np.stack([.05 * u, v, still + 1], 1), thread, 2, seed=seed + 3)
    large = fbm(p, 0.14, 3, seed=seed + 5)
    s.height += 0.00010 * (warp + weft) + 0.0004 * fbm(p, 0.05, 2, seed=seed + 8)
    color = np.asarray(base) * (1 + 0.09 * large + 0.10 * (warp + weft))[:, None]
    s.color = mix(color, faded, 0.45 * np.clip(s.edge, 0, 1)) * (1 - 0.45 * s.cavity)[:, None]
    s.rough = np.full(len(p), 0.88)
    s.metal = still


def leather(s, base=(0.075, 0.05, 0.034), seed=0):
    from .noise import cells

    p = s.p
    d1, d2, ident = cells(p, 0.0045, seed)
    large = fbm(p, 0.07, 4, seed=seed + 1)
    s.height += -0.0002 * (1 - smoothstep(0.02, 0.2, d2 - d1)) + 0.0005 * large
    worn = np.clip(s.edge * 1.3 * (0.7 + large), 0, 1)
    color = np.asarray(base) * (1 + 0.4 * large + 0.15 * (ident - 0.5))[:, None]
    s.color = mix(color, (0.19, 0.13, 0.085), 0.75 * worn) * (1 - 0.6 * s.cavity)[:, None]
    s.rough = np.clip(0.62 - 0.15 * worn + 0.15 * large, 0.35, 0.95)
    s.metal = np.zeros(len(p))
