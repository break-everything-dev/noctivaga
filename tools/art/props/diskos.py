"""The Diskos: a grey rod that opens into a yoke, and in the yoke a disc that spins.

Origin at the grip, head towards +Y, 1.6 m from the spike to the top of the disc.
`disc` turns about its own X axis; its lit cells are the eight nodes seg_0..seg_7.
"""

from __future__ import annotations

import numpy as np

from lib import quat
from lib.model import Part, grid_faces
from lib.noise import fbm, smoothstep
from lib.paint import groove, leather, metal, mix

HUB = np.array([0, .660, 0])
RADIUS = .218


def lathe(name, profile, paint, sides=16, axis="y", facet=False, **kwargs):
    """Turn a profile [(radius, along), ...] about an axis. facet: flat sides instead of round."""
    prof = np.asarray(profile, float)
    a = np.linspace(0, 2 * np.pi, sides + 1)
    ring = np.stack([np.cos(a), np.sin(a)], 1)
    verts, normals, faces, uvs, st, base = [], [], [], [], [], 0
    run = 0.0
    for (r0, y0), (r1, y1) in zip(prof[:-1], prof[1:]):
        length = np.hypot(r1 - r0, y1 - y0)
        if length < 1e-7:
            continue
        slope = np.array([(y1 - y0), -(r1 - r0)]) / length            # outward (radial, along)
        for k in range(sides):
            pair = [k, k + 1]
            mid = quat.normalize(ring[k] + ring[k + 1])
            for r, y, t in ((r0, y0, run), (r1, y1, run + length)):
                for j in pair:
                    verts.append((ring[j][0] * r, y, ring[j][1] * r))
                    d = mid if facet else ring[j]
                    normals.append((d[0] * slope[0], slope[1], d[1] * slope[0]))
                    uvs.append((a[j] * max(r0, r1), t))
                    st.append((a[j], y))
            faces += [(base, base + 2, base + 3), (base, base + 3, base + 1)]
            base += 4
        run += length
    verts, normals = np.array(verts), quat.normalize(np.array(normals))
    faces = np.array(faces)
    fn = np.cross(verts[faces[:, 1]] - verts[faces[:, 0]], verts[faces[:, 2]] - verts[faces[:, 0]])
    keep = np.linalg.norm(fn, axis=1) > 1e-12
    if np.sum(fn * normals[faces[:, 0]]) < 0:
        faces = faces[:, ::-1]
    faces = faces[keep]
    if axis == "x":
        verts, normals = verts[:, [1, 0, 2]] * (1, 1, 1), normals[:, [1, 0, 2]]
        faces = faces[:, ::-1]
    part = Part(name, verts, faces, paint, uv=np.array(uvs), st=np.array(st), normals=normals, **kwargs)
    return part


def ring_section(inner, outer, start, stop, half, steps, bevel=.0015):
    """A flat curved cell (part of a ring) with a small bevel, in the YZ plane about the origin."""
    a = np.linspace(start, stop, steps)
    rows = [(inner, half * .4), (inner + bevel, half), (outer - bevel, half), (outer, half * .4)]
    verts = np.array([[(x, np.cos(t) * r, np.sin(t) * r) for t in a] for r, x in rows])
    return verts


def build(add):
    """add(part, node) receives every part, in place, and the node it belongs to."""
    # Rod: eight-sided, in three telescoping lengths with collars, a spike at the foot.
    rod = [(.0005, -.740), (.0100, -.700), (.0165, -.672), (.0165, -.660), (.0128, -.655), (.0128, -.372), (.0172, -.366), (.0190, -.358),
           (.0190, -.338), (.0172, -.330), (.0142, -.324), (.0142, -.120)]
    add(lathe("rod_low", rod, "staff", 8, facet=True, density=2.2), "staff")
    grip = [(.0142, -.122), (.0178, -.118), (.0178, -.108), (.0168, -.104), (.0172, .0), (.0168, .104), (.0178, .108), (.0178, .118), (.0142, .122)]
    add(lathe("grip", grip, "grip", 12, density=2.6), "staff")
    upper = [(.0142, .120), (.0142, .318), (.0172, .324), (.0190, .332), (.0190, .350), (.0172, .358), (.0150, .364), (.0170, .400)]
    add(lathe("rod_high", upper, "staff", 8, facet=True, density=2.2), "staff")

    # Yoke: two cheeks that spring from the rod, pass the disc on both sides and hold its axle.
    for sign in (-1, 1):
        path = [(.0, .388), (.017, .425), (.0235, .470), (.0235, .560), (.0225, .640), (.0225, .690), (.016, .712)]
        wide = [.020, .023, .021, .019, .025, .023, .006]
        add(strut(f"cheek_{sign}", path, wide, .0068, sign), "staff")
        boss = lathe(f"boss_{sign}", [(.0245, .018), (.0245, .026), (.0225, .031), (.0165, .034), (.012, .0385), (.0005, .0395)], "staff", 16, axis="x", density=2.5)
        if sign < 0:
            boss.verts, boss.normals, boss.faces = boss.verts * (-1, 1, 1), boss.normals * (-1, 1, 1), boss.faces[:, ::-1]
        boss.verts = boss.verts + HUB
        add(boss, "staff")
    # The back of the disc is guarded by a crescent: from the side it has the look of a battle-axe.
    add(crescent(), "staff")

    for k in range(-1, 8):
        part = blade() if k < 0 else cell(k)
        part.verts = part.verts + HUB
        add(part, "disc" if k < 0 else f"seg_{k}")


def strut(name, path, wide, thick, sign):
    p = np.array(path)
    m = len(p)
    section = np.array([(-1, -.35), (-.8, .5), (0, .8), (.8, .5), (1, -.35), (.8, -.6), (-.8, -.6), (-1, -.35)])
    t = np.gradient(p, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    n = np.stack([t[:, 1], -t[:, 0]], 1)
    verts = []
    for i in range(m):
        for u, v in section:
            x, y = p[i] + n[i] * v * thick
            verts.append((sign * x, y, u * wide[i]))
    verts = np.array(verts)
    faces = grid_faces(m, len(section))
    centre = np.repeat(np.stack([sign * p[:, 0], p[:, 1], 0 * p[:, 0]], 1), len(section), 0)
    return _flat(name, verts, faces, centre, "staff", density=2.4)


def _flat(name, verts, faces, centre, paint, **kwargs):
    """Unshare vertices so that every facet is flat, facing away from `centre`."""
    tri = verts[faces]
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    out = np.sum(fn * (tri.mean(1) - centre[faces].mean(1)), 1)
    faces = np.where(out[:, None] < 0, faces[:, ::-1], faces)
    good = np.linalg.norm(fn, axis=1) > 1e-12
    from lib.scene import to_object
    from lib.hard import finish
    import bpy

    obj = to_object(name, verts, faces[good])
    import bmesh

    b = bmesh.new()
    b.from_mesh(obj.data)
    bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-6)
    bmesh.ops.dissolve_limit(b, angle_limit=.01, verts=b.verts, edges=b.edges)
    b.to_mesh(obj.data)
    b.free()
    made = finish(obj, bevel=.0012, segments=2, angle=18)
    bpy.data.objects.remove(obj)
    return Part(name, made["verts"], made["faces"], paint, normals=made["normals"], **kwargs)


def crescent():
    """Guard behind the disc (towards -Z). It grows out of the yoke and ends above in a point."""
    a = np.radians(np.linspace(181, 338, 27))
    k = np.linspace(0, 1, 27)
    inner = RADIUS + .010
    body = np.sin(np.pi * np.clip(.24 + .76 * k, 0, 1)) ** .75
    outer = inner + .008 + .040 * body + .016 * np.maximum(0, 1 - np.abs(k - .52) * 9)
    half = .0045 + .008 * body
    verts = []
    for t, r, h in zip(a, outer, half):
        d = np.array([0, np.cos(t), np.sin(t)])
        for x, q in ((-h * .5, inner), (h * .5, inner), (h, inner + (r - inner) * .35), (0, r), (-h, inner + (r - inner) * .35), (-h * .5, inner)):
            verts.append(HUB + d * q + np.array([x, 0, 0]))
    verts = np.array(verts)
    faces = grid_faces(27, 6)
    centre = np.repeat(np.array([HUB + np.array([0, np.cos(t), np.sin(t)]) * (inner + (r - inner) * .4) for t, r in zip(a, outer)]), 6, 0)
    part = _flat("crescent", verts, faces, centre, "staff", density=2.4)
    return part


def blade():
    """A thin disc, thick at the hub, hollow-ground to an edge with sixteen shallow scallops."""
    around, prof = 96, [(.0, .0160), (.022, .0160), (.030, .0125), (.052, .0110), (.056, .0085), (.146, .0062), (.150, .0074), (.158, .0070),
                        (.176, .0040), (.206, .0014), (1.0, .0002)]
    a = np.linspace(0, 2 * np.pi, around + 1)
    rim = RADIUS - .0055 * (np.abs(np.sin(a * 8)) ** .7)
    verts, st = [], []
    for side in (1, -1):
        for r, x in prof:
            for j, t in enumerate(a):
                q = rim[j] if r == 1.0 else r
                verts.append((side * x, np.cos(t) * q, np.sin(t) * q))
                st.append((t, q, side, 0))
    verts, st = np.array(verts), np.array(st)
    m = len(prof)
    one = grid_faces(m, around + 1)
    faces = np.vstack([one, one + m * (around + 1)])
    fn = np.cross(verts[faces[:, 1]] - verts[faces[:, 0]], verts[faces[:, 2]] - verts[faces[:, 0]])
    keep = np.linalg.norm(fn, axis=1) > 1e-12
    side = np.sign(verts[faces].mean(1)[:, 0])
    faces = np.where((fn[:, 0] * side < 0)[:, None], faces[:, ::-1], faces)[keep]
    uv = np.stack([verts[:, 1] + (verts[:, 0] < 0) * .5, verts[:, 2]], 1)
    part = Part("disc", verts, faces, "blade", uv=uv, st=st, density=4.0)
    part.data["island"] = (st[:, 2] < 0).astype(int)
    from lib.model import smooth_normals
    n = smooth_normals(verts, faces, 1e-6)
    # Keep the ground edge crisp: both faces keep their own normals there.
    part.normals = n
    return part


def cell(k):
    """One lit cell: a curved window on both faces of the disc."""
    start, stop = np.radians(45 * k + 4.5), np.radians(45 * k + 40.5)
    a = np.linspace(start, stop, 9)
    verts, faces, st, normals = [], [], [], []
    for side in (1, -1):
        base = len(verts)
        rows = [(.066, .0088), (.070, .0106), (.132, .0092), (.136, .0070)]
        for r, x in rows:
            for t in a:
                verts.append((side * x, np.cos(t) * r, np.sin(t) * r))
                st.append((t - start, r, side, stop - start))
                normals.append((side, 0, 0))
        faces.append(grid_faces(4, 9) + base)
    verts, faces = np.array(verts), np.vstack(faces)
    fn = np.cross(verts[faces[:, 1]] - verts[faces[:, 0]], verts[faces[:, 2]] - verts[faces[:, 0]])
    side = np.sign(verts[faces].mean(1)[:, 0])
    faces = np.where((fn[:, 0] * side < 0)[:, None], faces[:, ::-1], faces)
    uv = np.stack([verts[:, 1] + (verts[:, 0] < 0) * .5, verts[:, 2]], 1)
    part = Part(f"seg_{k}", verts, faces, "cell", uv=uv, st=np.array(st), normals=np.array(normals, float), density=3.0, material="cell")
    part.data["island"] = (np.array(st)[:, 2] < 0).astype(int)
    return part


# -- surfaces ---------------------------------------------------------------

def staff(s):
    metal(s, base=(.20, .21, .225), bright=(.60, .61, .62), rough=.34, seed=41, hammer=.3)
    y = s.p[:, 1]
    _x, z = s.p[:, 0], s.p[:, 2]
    if s.name.startswith("rod"):
        # The ember line: a hair-thin seam down two opposite sides of the rod.
        near = np.abs(z)
        line = (1 - smoothstep(.0009, .0016, near)) * (((y > -.64) & (y < -.375)) | ((y > -.318) & (y < -.13)) | ((y > .13) & (y < .312)))
        s.height -= .0008 * line
        s.glow[:] = line[:, None] * .8
        rings = np.abs(((y / .012) % 1) - .5) < .10
        collar = ((y > -.372) & (y < -.326)) | ((y > .320) & (y < .362))
        s.height -= .0005 * (rings & collar)
        s.color[rings & collar] *= .45
    elif s.name.startswith("cheek"):
        rib = np.abs(np.abs(z) - .009) < .0011
        s.height -= .0007 * (rib & (y > .44) & (y < .60))
        s.color[rib & (y > .44) & (y < .60)] *= .4
        line = (np.abs(z) < .0012) & (y > .45) & (y < .60)
        s.glow[:] = np.maximum(s.glow, (line * .8)[:, None])
        s.height -= .0008 * line
    elif s.name == "crescent":
        r = np.hypot(y - HUB[1], z)
        bright = smoothstep(RADIUS + .024, RADIUS + .05, r) * .5
        s.color = mix(s.color, (.55, .56, .57), bright)
        s.rough -= .12 * bright


def grip(s):
    """Dark cord wound over leather, polished by hands."""
    leather(s, (.050, .034, .024), seed=44)
    a, y = s.st[:, 0], s.st[:, 1]
    turn = ((y / .0062) + a / (2 * np.pi)) % 1
    wound = np.abs(y) < .102
    s.height += .0011 * np.sqrt(np.clip(1 - (2 * turn - 1) ** 2, 0, 1)) * wound
    s.color *= (.55 + .45 * np.sin(np.pi * turn))[:, None] * np.where(wound, 1, 1)[:, None]
    ends = np.abs(y) > .1045
    keep = s.height.copy(), s.color.copy(), s.rough.copy(), s.metal.copy()
    metal(s, seed=45)
    for name, old in zip(("height", "color", "rough", "metal"), keep):
        setattr(s, name, mix(old, getattr(s, name), ends.astype(float)))


def blade_shade(s):
    metal(s, base=(.26, .27, .285), bright=(.70, .71, .73), rough=.26, seed=47, hammer=0, dirt=.5)
    t, r = s.st[:, 0], s.st[:, 1]
    # Turned on a lathe: fine circles; ground at the edge: strokes that follow the radius.
    s.height += .00005 * np.sin(r / .00045) * (r < .150)
    strokes = fbm(np.stack([t * 60, r * 8, 0 * t], -1), 1.0, 2, seed=3)
    s.height += .00007 * strokes * (r > .158)
    s.rough += .05 * strokes * (r > .158)
    cells = groove(np.minimum(np.abs(r - .062), np.abs(r - .140)), .0016)
    s.height -= .0009 * cells
    s.color *= (1 - .7 * cells)[:, None]
    # Eight letters of the Word round the rim, beaten in: heavy strokes and one light.
    phase = (t / (2 * np.pi) * 8) % 1 * 3.6
    mark = np.zeros(len(t))
    for beat, heavy in ((.45, 1), (1.35, 1), (1.80, 0), (2.25, 1)):
        mark = np.maximum(mark, (np.abs(phase - beat) < (.10 if heavy else .045)) * 1.0)
    mark *= (np.abs(r - .1535) < .0036)
    s.height -= .0006 * mark
    s.color *= (1 - .75 * mark)[:, None]
    edge = smoothstep(.188, .208, r)
    s.color = mix(s.color, (.78, .79, .80), .8 * edge)
    s.rough = np.clip(s.rough - .08 * edge, .12, 1)


def cell_shade(s):
    """Milk glass in a dark bed: near black at rest, evenly lit when charged."""
    along, r, span = s.st[:, 0], s.st[:, 1], s.st[:, 3]
    border = np.minimum(np.minimum(along, span - along) * r, np.minimum(r - .070, .132 - r))
    lit = smoothstep(.0006, .0030, border)
    ribs = .72 + .28 * np.cos(along / span * 2 * np.pi * 5) ** 2
    haze = .85 + .15 * fbm(s.p, .02, 3, seed=8)
    s.color = mix(np.tile((.03, .035, .04), (len(r), 1)), (.16, .20, .23), lit)
    s.rough[:] = .22
    s.metal[:] = 0
    s.height += .0005 * lit + .0002 * np.cos(along / span * 2 * np.pi * 5) * lit
    s.glow[:] = (lit * ribs * haze)[:, None]


SHADERS = {"staff": staff, "grip": grip, "blade": blade_shade, "cell": cell_shade}
MATERIALS = {"main": dict(emissive=(1.0, .50, .20), strength=1.2), "cell": dict(emissive=(.55, .80, 1.0), strength=1.0)}
# node: (parent, origin in the model)
NODES = {"staff": (None, (0, 0, 0)), "disc": (None, HUB), **{f"seg_{k}": ("disc", HUB) for k in range(8)}}
TEXTURES = dict(size=2048, reach=.10, edge=.003, cavity=.008, sizes={"emission": 1024})
