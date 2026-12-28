"""Props made from the characters themselves: empty armour, and the statue in the Hall of Honour."""

from __future__ import annotations

import pickle

import numpy as np

from lib import quat
from lib.cloth import skin
from lib.glb import GlbWriter
from lib.model import Part
from lib.noise import cells, fbm, smoothstep
from lib.paint import mix
from lib.sdf import Sculpt, box
from lib.stage import Stage


def load(root, name):
    """A finished character from the build cache (build it first)."""
    path = root / "build/art" / f"{name}.pickle"
    if not path.exists():
        raise SystemExit(f"[art] {name} has to be built before the props that are made from it")
    return pickle.loads(path.read_bytes())


def frozen(model, clip, frame, drop=()):
    """Vertices and normals of a model in one frame of a clip. drop: parts to leave out."""
    rot, pos = clip.fk()
    dense = np.zeros((len(model.v), len(model.skel.names)))
    np.put_along_axis(dense, model.joint.astype(int), model.weight, 1)
    v, m = skin(model.v, dense, model.skel, (rot[frame], pos[frame]))
    n = quat.normalize(np.einsum("ikl,il->ik", m[:, :3, :3], model.n))
    t = np.concatenate([quat.normalize(np.einsum("ikl,il->ik", m[:, :3, :3], model.t[:, :3])), model.t[:, 3:]], 1)
    gone = np.array([p.name.startswith(tuple(drop)) if drop else False for p in model.parts])
    return v, n, t, model.f[~gone[model.tri_part]]


def armour_empty(root, folder):
    """A watchman's armour with nobody in it, slumped where it knelt. It borrows the watchman's textures."""
    model = load(root, "watchman")
    skel = model.skel
    s = Stage.stand(skel, .1)
    s.clip = s.clip.turn("upperarm_l", z=-74).turn("upperarm_r", z=74)
    s.hips(y=-.52, z=-.10, pitch=24, keep_feet=False)
    for bone, x in (("thigh_l", -98), ("thigh_r", -92), ("calf_l", 132), ("calf_r", 128), ("foot_l", 30), ("foot_r", 34)):
        s.clip = s.clip.turn(bone, x=x)
    s.spine(pitch=30, roll=9).head(pitch=42, roll=-14, yaw=10)
    s.clip = s.clip.turn("upperarm_l", x=-20, z=6).turn("upperarm_r", x=-34, z=-4).turn("lowerarm_l", x=-12).turn("lowerarm_r", x=-30)
    v, n, t, f = frozen(model, s.clip, 0, drop=("suit", "glove"))
    v = v - (0, v[:, 1].min(), 0)
    out = GlbWriter()
    used, tri = np.unique(f, return_inverse=True)
    textures = {k: f"../watchman/{name}" for k, name in model.textures.items() if k != "emission"}
    prim = {"attributes": {"POSITION": out.array(v[used].astype(np.float32), 34962, True), "NORMAL": out.array(n[used].astype(np.float32), 34962),
                           "TANGENT": out.array(t[used].astype(np.float32), 34962), "TEXCOORD_0": out.array(model.uv[used].astype(np.float32), 34962)},
            "material": out.material("armour_empty", textures, double_sided=True), "indices": out.array(tri.astype(np.uint32).ravel(), 34963)}
    out.node("armour_empty", mesh=out.add("meshes", {"name": "armour_empty", "primitives": [prim]}))
    out.save(folder / "armour_empty.glb")


def statue(root, m2m):
    """A man in broken armour that carries a maid for ever: the two of them turned to one stone, 2.9 m with its plinth."""
    from characters import naani_motion, wanderer_motion
    from characters.human import reduce
    from lib.scene import apply_modifiers, from_object, to_object
    import bpy

    him, her = load(root, "wanderer"), load(root, "naani")
    his = wanderer_motion.make(him, m2m, ["carry_idle"])[0]["carry_idle"]
    hers = naani_motion.make(her, m2m, ["carried"])[0]["carried"]
    v1, _, _, f1 = frozen(him, his, 0, drop=("roll", "cinch", "roll_strap", "flower"))
    v2, _, _, f2 = frozen(her, hers, 0, drop=("cloak", "collar", "eye", "lid"))
    rot, pos = his.fk()
    i = him.skel.index["carry"]
    turn = quat.mul(rot[0, i], quat.inv(him.skel.rest_global()[0][i]))
    v2 = quat.rotate(turn, v2) + pos[0, i]
    size = 1.38
    verts = np.vstack([v1, v2]) * size + (0, .34, 0)
    obj = to_object("both", verts, np.vstack([f1, f2 + len(v1)]))
    mod = obj.modifiers.new("r", "REMESH")
    mod.mode, mod.voxel_size = "VOXEL", .013
    smooth = obj.modifiers.new("s", "SMOOTH")
    smooth.factor, smooth.iterations = .5, 3
    apply_modifiers(obj)
    v, f = from_object(obj, evaluated=False)
    bpy.data.objects.remove(obj)
    f = np.array([t for q in f for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3]))[: len(q) - 2]])
    v, f = reduce(v, f, 14000)
    base = Sculpt().add(box((0, .17, .05), (.62, .17, .62), None, .03)).displace(lambda p: .004 * fbm(p, .08, 4, seed=2))
    bv, bf = reduce(*base.mesh(.016), 900)
    parts = [Part("figures", np.asarray(v, float), f, "marble", density=1.0), Part("plinth", bv, bf, "marble", form=base)]

    def marble(s):
        big, mid, fine = fbm(s.p, .5, 4, seed=1), fbm(s.p, .08, 4, seed=2), fbm(s.p, .010, 3, seed=3)
        s.color = np.tile((.235, .232, .225), (len(s.p), 1)) * (1 + .18 * big + .12 * mid + .06 * fine)[:, None]
        vein = smoothstep(.93, .99, 1 - np.abs(fbm(s.p + .1 * fbm(s.p, .3, 2, seed=5)[:, None], .45, 4, seed=6)))
        s.color = mix(s.color, (.12, .115, .115), .5 * vein)
        dust = smoothstep(.35, .95, s.n[:, 1]) * (.6 + .5 * mid)
        s.color = mix(s.color, (.33, .32, .30), .5 * np.clip(dust, 0, 1))
        s.color *= (1 - .70 * s.cavity)[:, None]
        # Hands have worn the edge of the plinth.
        s.rough = np.clip(.62 + .15 * fine + .2 * dust - .3 * s.edge, .25, 1)
        s.height += .0008 * mid + .0004 * fine
        d1, d2, _ = cells(s.p, .11, 7)
        s.height -= .0015 * (1 - smoothstep(0, .02, d2 - d1)) * smoothstep(.2, .5, big)

    return parts, {"marble": marble}, dict(size=2048, metallic=0.0, cavity=.03)
