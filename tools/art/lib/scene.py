"""Small Blender helpers: scene set-up, mesh exchange with numpy, preview renders."""

from __future__ import annotations

import math

import bpy
import numpy as np
from mathutils import Matrix, Vector


def reset():
    """Empty file, Cycles on the CPU, colours as authored."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 3
    scene.view_settings.view_transform = "Standard"
    return scene


def to_object(name, verts, faces, uvs=None, collection=None):
    """Make a mesh object. Input is Y-up glTF space; Blender gets Z-up."""
    verts = np.asarray(verts, np.float64)
    data = bpy.data.meshes.new(name)
    data.from_pydata(np.stack([verts[:, 0], -verts[:, 2], verts[:, 1]], 1).tolist(), [],
                     [list(map(int, f)) for f in faces])
    if uvs is not None:
        layer = data.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", np.asarray(uvs, np.float32).ravel())
    data.update()
    obj = bpy.data.objects.new(name, data)
    (collection or bpy.context.scene.collection).objects.link(obj)
    return obj


def from_object(obj, evaluated=True):
    """Return (verts Y-up, list of face index tuples) after modifiers."""
    if evaluated:
        graph = bpy.context.evaluated_depsgraph_get()
        data = bpy.data.meshes.new_from_object(obj.evaluated_get(graph))
    else:
        data = obj.data
    co = np.empty(len(data.vertices) * 3, np.float32)
    data.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    faces = [tuple(p.vertices) for p in data.polygons]
    return np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1), faces


def select_only(*objects):
    for other in bpy.context.selected_objects:
        other.select_set(False)
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]


def apply_modifiers(obj):
    select_only(obj)
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def _area(name, location, target, size, power, color):
    light = bpy.data.lights.new(name, "AREA")
    light.size, light.energy, light.color = size, power, color
    obj = bpy.data.objects.new(name, light)
    obj.location = location
    obj.rotation_euler = (Vector(target) - Vector(location)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(obj)
    return obj


def light_rig(kind, center=(0, 0, 1), size=2.0):
    """clay: soft studio. fire: what the player sees, ember light from behind."""
    world = bpy.context.scene.world or bpy.data.worlds.new("w")
    bpy.context.scene.world = world
    world.use_nodes = True
    back = world.node_tree.nodes.get("Background") or world.node_tree.nodes.new("ShaderNodeBackground")
    cx, cy, cz = center
    s = size
    if kind == "clay":
        back.inputs[0].default_value = (0.25, 0.27, 0.3, 1)
        back.inputs[1].default_value = 0.8
        _area("key", (cx - 1.6 * s, cy - 2 * s, cz + 1.8 * s), center, s, 90 * s * s, (1, 0.95, 0.88))
        _area("rim", (cx + 1.8 * s, cy + 1.8 * s, cz + 1.2 * s), center, s, 80 * s * s, (0.7, 0.8, 1))
    else:
        back.inputs[0].default_value = (0.035, 0.045, 0.06, 1)
        back.inputs[1].default_value = 0.6
        _area("fire", (cx + 1.2 * s, cy - 2.2 * s, cz + 0.1 * s), center, 0.5 * s, 110 * s * s, (1, 0.36, 0.1))
        _area("sky", (cx - 1.5 * s, cy + 1.5 * s, cz + 2.5 * s), center, 2 * s, 14 * s * s, (0.5, 0.65, 0.9))


def camera(yaw_deg, center, distance, height=0.0, fov=35.0, name="cam"):
    """yaw 0 looks at the front (the model faces -Y in Blender), 180 at the back."""
    cam = bpy.data.objects.get(name)
    if cam is None:
        cam = bpy.data.objects.new(name, bpy.data.cameras.new(name))
        bpy.context.scene.collection.objects.link(cam)
    cam.data.angle = math.radians(fov)
    yaw = math.radians(yaw_deg)
    cam.location = Vector(center) + Vector((math.sin(yaw) * distance, -math.cos(yaw) * distance, height))
    cam.rotation_euler = (Vector(center) - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


def render(path, width=480, height=640, samples=24):
    scene = bpy.context.scene
    scene.cycles.samples = samples
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.filepath = str(path)
    scene.render.image_settings.file_format = "PNG"
    bpy.ops.render.render(write_still=True)


def turntable(path, center, distance, yaws=(0, 45, 90, 180, 215), height=0.2,
              width=400, tall=700, samples=16, fov=35.0):
    """Render several yaws and paste them side by side into one image."""
    from pathlib import Path

    from PIL import Image

    path = Path(path)
    frames = []
    for i, yaw in enumerate(yaws):
        camera(yaw, center, distance, height, fov)
        part = path.with_name(f"{path.stem}_{i}.png")
        render(part, width, tall, samples)
        frames.append(Image.open(part).convert("RGB"))
        part.unlink()
    sheet = Image.new("RGB", (width * len(frames), tall))
    for i, frame in enumerate(frames):
        sheet.paste(frame, (i * width, 0))
    sheet.save(path)


def clay_material(color=(0.5, 0.5, 0.5), roughness=0.6, metallic=0.0, name="clay"):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def y_up(matrix):
    """Convert a glTF-space 4x4 to Blender space."""
    turn = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    return turn @ Matrix(matrix) @ turn.inverted()
