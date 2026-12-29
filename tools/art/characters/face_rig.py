"""What moves in a face: its bones, a mouth that opens, and the soft weights that let it smile.

All bones hang on `head` and stand parallel to the body's axes at rest. The game
moves them in src/core/face/face.gd; docs/ASSETS.md lists their useful ranges.
"""

from __future__ import annotations

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

from lib.model import Part, auto_weights, grid_faces, smooth_normals
from lib.noise import fbm, smoothstep
from lib.paint import mix

from . import face
from .face import EYE, EYE_R, lip_line
from .human import radii as body_radii
from .human import reduce

CORNER = .0225          # half the width of the mouth
SPLIT = .0205           # how far from the middle the lips really part
HINGE = (0, 1.692, -.004)
CHEEK = np.array([.0400, 1.6810, .0530])
BROW = np.array([.0205, 1.7345, .0700])
BOUNDS = (np.array([-.13, 1.455, -.14]), np.array([.13, 1.845, .12]))


def corner(look):
    return np.array([CORNER, lip_line(look, CORNER), .0660])


def add_bones(skel, look):
    """The lids turn about the middle of the eye, so they slide over the ball; the jaw turns at the ears."""
    axes = (0, 1, 0), (0, 0, 1)
    skel.add("jaw", "head", HINGE, *axes)
    for side, k in (("l", 1), ("r", -1)):
        for name, at in (("eyelid", EYE), ("eye", EYE), ("lidlow", EYE), ("mouth", corner(look)), ("cheek", CHEEK), ("brow", BROW)):
            skel.add(f"{name}_{side}", "head", at * np.array([k, 1, 1]), *axes)


# -- mesh ---------------------------------------------------------------------

def _swell(p, by=1.5):
    """Space blown up round the mouth and the eyes: what is decimated there keeps smaller triangles."""
    out = np.zeros_like(p)
    for at, size in (((0, 1.646, .072), (.030, .020, .024)), (EYE + (0, -.004, .008), .017), (EYE * (-1, 1, 1) + (0, -.004, .008), .017)):
        away = p - at
        out += by * np.exp(-np.sum((away / size) ** 2, 1))[:, None] * away
    return out


def _reduce_finely(v, f, triangles):
    v, f = reduce(v + _swell(v), f, triangles)
    p = v.copy()
    for _ in range(120):
        p += .5 * (v - _swell(p) - p)
    return p, f


def split_lips(v, f, look):
    """Cut the surface along the line between the lips.

    Returns vertices, faces, the upper edge from end to end, the matching lower edge
    (they share both ends) and a mask of the vertices below the line.
    """
    above = _one_line(v[:, 1] - lip_line(look, v[:, 0]) >= 0, f)
    edges = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1)
    edges = np.unique(edges[above[edges[:, 0]] != above[edges[:, 1]]], axis=0)
    ga, gb = (v[e, 1] - lip_line(look, v[e, 0]) for e in edges.T)
    t = np.where(ga * gb < 0, ga / np.where(ga == gb, 1, ga - gb), .5)
    at = v[edges[:, 0]] + (v[edges[:, 1]] - v[edges[:, 0]]) * t[:, None]
    ok = (np.abs(at[:, 0]) < SPLIT) & (at[:, 2] > .055)
    edges, at = edges[ok], at[ok]
    new = {tuple(e): len(v) + k for k, e in enumerate(edges)}
    faces, links = [], []
    for tri in f:
        cut = [new.get(tuple(sorted((tri[k], tri[(k + 1) % 3])))) for k in range(3)]
        count = sum(c is not None for c in cut)
        if count == 0:
            faces.append((tri, None))
        elif count == 1:
            k = next(i for i in range(3) if cut[i] is not None)
            a, b, c, m = tri[k], tri[(k + 1) % 3], tri[(k + 2) % 3], cut[k]
            faces += [((a, m, c), None), ((m, b, c), None)]
        else:
            k = next(i for i in range(3) if cut[i] is None)             # the edge that stays whole is b-c
            b, c, a = tri[k], tri[(k + 1) % 3], tri[(k + 2) % 3]
            ca, ab = cut[(k + 1) % 3], cut[(k + 2) % 3]
            faces += [((a, ab, ca), above[a]), ((ab, b, c), above[b]), ((ab, c, ca), above[b])]
            links.append((ab, ca))
    v = np.vstack([v, at])
    order = _walk(links, v[:, 0])
    twin = {i: len(v) + k for k, i in enumerate(order[1:-1])}
    v = np.vstack([v, v[list(twin)]])
    out = [tuple(twin.get(i, i) for i in t) if up is not None and not up else tuple(t) for t, up in faces]
    lower = np.zeros(len(v), bool)
    lower[:len(above)] = ~above
    lower[list(twin.values())] = True
    return v, np.array(out), np.array(order), np.array([twin.get(i, i) for i in order]), lower


def _front(v, f):
    """Which triangles are the face proper: one patch, from ear to ear and from the hair to the chin."""
    middle = v[f].mean(1)
    normal = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    down = normal[:, 1] / np.maximum(np.linalg.norm(normal, axis=1), 1e-12) < -.70
    x, y, z = middle.T
    inside = (np.abs(np.arctan2(x, z + .020)) < np.radians(66)) & (y > 1.604) & (y < 1.795) & ~((y < 1.632) & ((down & (z < .052)) | (z < .030)))
    pairs = np.concatenate([f[inside][:, [0, 1]], f[inside][:, [1, 2]]])
    _, patch = connected_components(coo_matrix((np.ones(len(pairs)), pairs.T), (len(v), len(v))), directed=False)
    biggest = np.bincount(patch[f[inside][:, 0]]).argmax()
    return inside & (patch[f[:, 0]] == biggest)


def _one_line(above, f):
    """Small islands that lie on the wrong side of the line join their surroundings."""
    pairs = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    pairs = pairs[above[pairs[:, 0]] == above[pairs[:, 1]]]
    n = len(above)
    _, island = connected_components(coo_matrix((np.ones(len(pairs)), pairs.T), (n, n)), directed=False)
    size = np.bincount(island)
    main = [np.argmax(np.where(np.isin(np.arange(len(size)), island[above == side]), size, 0)) for side in (True, False)]
    return np.where(np.isin(island, main), above, ~above)


def _walk(links, x):
    """The points of a chain of pairs, from its left end to its right end."""
    near = {}
    for a, b in links:
        near.setdefault(a, []).append(b)
        near.setdefault(b, []).append(a)
    ends = sorted((i for i, others in near.items() if len(others) == 1), key=lambda i: x[i])
    if len(ends) != 2:
        raise ValueError(f"the line between the lips has {len(ends)} ends")
    chain = [ends[0]]
    while chain[-1] != ends[1]:
        chain.append(next(i for i in near[chain[-1]] if i not in chain[-2:]))
    if len(chain) != len(near):
        raise ValueError("the line between the lips is not one line")
    return chain


def rig_weights(v, look, lower=None):
    """Share of every face bone, {name: weight}, for points of the resting face.

    lower: which points belong below the line; by their height if left out.
    """
    x, y, z = v.T
    ax = np.abs(x)
    gap = y - lip_line(look, np.minimum(ax, .035))
    lower = (gap < 0) if lower is None else lower
    out = {}
    for side, k in (("l", 1), ("r", -1)):
        # Wider than high: a smile stretches the whole lip, not only its end.
        off = (v - corner(look) * (k, 1, 1)) / (1.35, 1, 1.6)
        out[f"mouth_{side}"] = np.exp(-np.sum(off**2, 1) / .0125**2) * smoothstep(.020, .045, z)
    # The lips part sharply in the middle; towards the corners and on the cheek the pull is shared.
    soft = smoothstep(.007, -.024, gap)
    share = smoothstep(.0105, SPLIT + .001, ax)
    gate = lower * (1 - share) + soft * share
    for side in "lr":
        out[f"mouth_{side}"] *= 1 - .65 * gate
    held = np.minimum(out["mouth_l"] + out["mouth_r"], 1)
    jaw = gate * smoothstep(-.012, .034, z) * smoothstep(1.578, 1.604, y) * (1 - .55 * smoothstep(.030, .062, ax))
    out["jaw"] = jaw * (1 - held)
    for side, k in (("l", 1), ("r", -1)):
        mine = smoothstep(-.004, .004, x * k)
        eye = v - EYE * (k, 1, 1)
        far = np.linalg.norm(eye, axis=1)
        near = 1 - smoothstep(EYE_R + .0024, EYE_R + .0080, far)
        out[f"lidlow_{side}"] = near * smoothstep(.0010, -.0036, eye[:, 1]) * (1 - smoothstep(.0105, .0150, np.abs(eye[:, 0]))) * (z > EYE[2] - .002)
        off = (v - CHEEK * (k, 1, 1)) / (1.05, 1, 1.4)
        out[f"cheek_{side}"] = np.exp(-np.sum(off**2, 1) / .0185**2) * smoothstep(EYE_R + .001, EYE_R + .009, far) * smoothstep(.010, .035, z) * (1 - held) * mine
        off = (v - BROW * (k, 1, 1)) / (1.5, 1, 1.6)
        out[f"brow_{side}"] = np.exp(-np.sum(off**2, 1) / .0125**2) * smoothstep(EYE_R + .002, EYE_R + .007, far) * mine
    total = np.maximum(sum(out.values()), 1)
    return {name: w / total for name, w in out.items()}


def apply_rig(part, skel, look, lower=None):
    """Hand part of the weight that the body's bones carry over to the bones of the face."""
    dense = np.zeros((len(part.verts), len(skel.names)))
    dense[:, :part.weights.shape[1]] = part.weights
    rig = rig_weights(part.verts, look, lower)
    dense *= 1 - sum(rig.values())[:, None]
    for name, w in rig.items():
        dense[:, skel.index[name]] += w
    part.weights = dense / dense.sum(1, keepdims=True)
    return part


# -- inside the mouth -----------------------------------------------------------

def _towards(verts, faces, wanted):
    """Wind triangles so that they face the way `wanted` (per triangle, or one for all) points."""
    tri = verts[faces]
    normal = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    faces = np.where((np.sum(normal * wanted, 1) < 0)[:, None], faces[:, ::-1], faces)
    return faces[np.linalg.norm(normal, axis=1) > 1e-11]


def cavity(skel, look, upper, lower):
    """A dark pocket behind the lips. upper, lower: the two edges, ends shared."""
    n = len(upper)
    k = np.sqrt(np.clip(1 - (upper[:, 0] / SPLIT) ** 2, 0, 1))[:, None]
    # narrower, up, back: how the lining runs from the edge of a lip to the throat.
    steps = ((1, 0, 0), (.985, -.0006, -.0020), (.94, .0044, -.0060), (.84, .0058, -.0200))
    rows = []
    for edge, sign in ((upper, 1), (lower, -1)):
        lip = rig_weights(edge, look, np.full(n, sign < 0))
        for depth, (narrow, up, back) in enumerate(steps):
            row = edge.copy()
            row[:, 0] *= 1 + (narrow - 1) * k[:, 0]
            rows.append((row + np.array([0, up * sign, back]) * k, lip, depth / 3, sign))
    rows = rows[:4] + rows[:3:-1]
    verts = np.vstack([r[0] for r in rows])
    faces = grid_faces(8, n)
    middle = np.array([0, lip_line(look, 0), upper[n // 2, 2] - .011])
    faces = _towards(verts, faces, middle - verts[faces].mean(1))
    depth = np.repeat([r[2] for r in rows], n)
    part = Part("mouth", verts, faces, "mouth", uv=np.stack([verts[:, 0], np.repeat(np.linspace(0, .032, 8), n)], 1),
                st=np.stack([depth, 0 * depth], 1), normals=smooth_normals(verts, faces), density=1.0)
    part.data["island"] = np.zeros(len(verts), int)
    w = np.zeros((len(verts), len(skel.names)))
    for r, (_, lip, deep, sign) in enumerate(rows):
        here = slice(r * n, (r + 1) * n)
        for name, share in lip.items():
            w[here, skel.index[name]] = share * (1 - deep)
        w[here, skel.index["jaw" if sign < 0 else "head"]] += deep * k[:, 0]
    w[:, skel.index["head"]] += np.maximum(1 - w.sum(1), 0)
    part.weights = w / w.sum(1, keepdims=True)
    return part


def teeth(look, upper):
    """The upper row, just behind the lip; a smile uncovers its edge."""
    x = np.linspace(-.0170, .0170, 19)
    front = np.interp(x, upper[:, 0], upper[:, 2]) - .0070 - .0020 * (x / .0170) ** 2
    line = lip_line(look, x * .6)
    rows = ((1, .0085, .0012), (1, .0040, .0), (1, .0004, .0003), (.97, .0002, .0022))
    verts = np.vstack([np.stack([x * s, line + up, front - back], 1) for s, up, back in rows])
    faces = _towards(verts, grid_faces(4, len(x)), np.array([0, -.3, 1.0]))
    st = np.stack([np.repeat([0, .4, .92, 1.0], len(x)), np.ones(len(verts))], 1)
    part = Part("teeth", verts, faces, "mouth", uv=verts[:, :2].copy(), st=st, normals=smooth_normals(verts, faces), bones="head", density=3.0)
    part.data["island"] = np.zeros(len(verts), int)
    return part


def mouth_shader(look):
    def mouth(s):
        deep, tooth = s.st[:, 0], s.st[:, 1] > .5
        x = s.p[:, 0]
        lining = mix(np.tile(np.asarray(look.lip_colour) * .62, (len(deep), 1)), (.006, .0018, .0018), smoothstep(.30, .62, deep))
        # Four teeth on each side, parted by soft grooves; they sink into the shadow of the lip and of the corners.
        place = np.abs(x) / .0082
        groove = np.exp(-((place - np.round(place)) / .055) ** 2)
        shade = (.30 + .70 * smoothstep(.0, .55, deep)) * (1 - .65 * smoothstep(.007, .0165, np.abs(x)))
        ivory = np.asarray((.46, .415, .34)) * ((1 - .62 * groove - .10 * look.age + .05 * fbm(s.p, .004, 2, seed=5)) * shade)[:, None]
        s.color = np.where(tooth[:, None], ivory, lining)
        s.rough = np.where(tooth, .24, .45 + .5 * smoothstep(.0, .4, deep))
        s.ao = np.where(tooth, .60 * (1 - .6 * smoothstep(.006, .016, np.abs(x))), .60 * (1 - .95 * smoothstep(.30, .66, deep)))
    return mouth


# -- a whole head -----------------------------------------------------------------

def add_head(model, skel, look, triangles=6000, density=3.8, bounds=BOUNDS, chest=None, crop=None, voxel=.0024):
    """Head, neck, mouth, eyes and lids. Call add_bones first.

    chest: a Sculpt that the neck runs into without a seam. crop: only the face, for a man in a
    helm: (half width, lowest y, highest y, hindmost z).
    """
    form = face.head_sculpt(look)
    if chest is not None:
        form.merge(chest, .022)
    if crop:
        half, low, high, back = crop
        bounds = np.array([-half, low, back]), np.array([half, high, .115])
    v, f = _reduce_finely(*form.mesh(voxel, bounds=bounds), triangles)
    v = form.project(v, 1, voxel)
    v, f, upper, under, lower = split_lips(v, f, look)
    head = Part("head", v, f, "skin", form=form, density=density)
    head.data["whole"] = _front(v, f)
    radii = {"head": .10, "neck_01": .05, "spine_top": .10}
    if chest is not None:
        radii = {**body_radii(), "head": .10, "neck_01": .05}
    head.weights = auto_weights(v, f, skel, radii, smooth=8)
    over = v[:, 1] > 1.59
    head.weights[over] = 0
    head.weights[over, skel.index["head"]] = 1
    model.add(apply_rig(head, skel, look, lower))
    model.add(cavity(skel, look, v[upper], v[under]))
    model.add(teeth(look, v[upper]))
    for part in face.eyes(skel):
        model.add(part)
        model.add_mirrored(part)
    return head
