class_name GrassField
extends Node3D
## Rings of grass tiles that keep themselves round the camera over one [Region].
##
## Every tile shows the same handful of clumps, so the whole field costs a few kilobytes. The
## shader puts each clump on the ground and hides where one ring ends and the next begins.

## Mesh, tile side in metres, clumps per square metre, and the ring (see grass.gdshader).
const RINGS: Array[Dictionary] = [
	{
		"mesh": "grass_near",
		"tile": 8.0,
		"density": 6.5,
		"ring": Vector4(-2, -1, 17, 22),
		"reach": 24.0
	},
	{
		"mesh": "grass_mid",
		"tile": 12.0,
		"density": 3.6,
		"ring": Vector4(15, 21, 42, 50),
		"reach": 52.0
	},
	{
		"mesh": "grass_far",
		"tile": 24.0,
		"density": 1.5,
		"ring": Vector4(40, 49, 118, 135),
		"reach": 136.0
	},
	{
		"mesh": "flower_daisy",
		"tile": 12.0,
		"density": 0.8,
		"ring": Vector4(-2, -1, 40, 48),
		"reach": 50.0
	},
	{
		"mesh": "flower_cup",
		"tile": 12.0,
		"density": 0.9,
		"ring": Vector4(-2, -1, 40, 48),
		"reach": 50.0
	},
	{
		"mesh": "flower_bell",
		"tile": 12.0,
		"density": 0.4,
		"ring": Vector4(-2, -1, 40, 48),
		"reach": 50.0
	},
]
const MESHES := "res://assets/models/meadow/%s.res"

@export var region: Region
@export var shader: Shader

## tile side, reach, nodes, and the cell they were last laid out for.
var _sets: Array[Dictionary] = []


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# After whoever moves or changes the camera, so that a cut never shows bare ground.
	process_priority = 1000
	WorldQuality.register(self)


func apply_quality(preset: QualityPreset) -> void:
	for child in get_children():
		child.free()
	_sets.clear()
	for index in RINGS.size():
		var spec := RINGS[index]
		var reach := (spec["reach"] as float) * clampf(preset.grass_reach / 60.0, 0.45, 1.0)
		_sets.append(_build(spec, index, reach, preset.scatter_density))


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for group in _sets:
		_follow(group, camera.global_position)


func _build(spec: Dictionary, index: int, reach: float, density: float) -> Dictionary:
	var tile: float = spec["tile"]
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = load(MESHES % spec["mesh"])
	multi.instance_count = maxi(roundi(tile * tile * (spec["density"] as float) * density), 1)
	var random := RandomNumberGenerator.new()
	random.seed = 77 + index
	for i in multi.instance_count:
		var turn := Basis(Vector3.UP, random.randf() * TAU)
		var at := Vector3(random.randf() * tile, 0.0, random.randf() * tile)
		multi.set_instance_transform(i, Transform3D(turn, at))
	multi.custom_aabb = AABB(Vector3(-1, -40, -1), Vector3(tile + 2, 100, tile + 2))
	var ring: Vector4 = spec["ring"]
	if ring.w > reach:
		ring.z = reach * 0.84
		ring.w = reach
	var material := _material(spec["mesh"], ring)
	var nodes: Array[MultiMeshInstance3D] = []
	for i in _slots(tile, reach, Vector3.ZERO).size() + 12:
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.material_override = material
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if index == 0
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		add_child(node)
		nodes.append(node)
	return {"tile": tile, "reach": reach, "nodes": nodes, "cell": Vector2i(1 << 20, 0)}


func _material(mesh: String, ring: Vector4) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	var ground := (
		(region.get_node(^"Ground").get_child(0) as MeshInstance3D).material_override
		as ShaderMaterial
	)
	for parameter: StringName in [
		&"height_map", &"shape_map", &"control_b", &"region_origin", &"region_cells"
	]:
		material.set_shader_parameter(parameter, ground.get_shader_parameter(parameter))
	material.set_shader_parameter(&"ring", ring)
	material.set_shader_parameter(&"flowers", mesh.begins_with("flower"))
	return material


func _follow(group: Dictionary, eye: Vector3) -> void:
	var tile: float = group["tile"]
	var cell := Vector2i(floori(eye.x / tile), floori(eye.z / tile))
	if cell == group["cell"]:
		return
	group["cell"] = cell
	var centre := Vector3((cell.x + 0.5) * tile, 0.0, (cell.y + 0.5) * tile)
	var slots := _slots(tile, group["reach"], centre)
	var nodes: Array[MultiMeshInstance3D] = group["nodes"]
	for i in nodes.size():
		nodes[i].visible = i < slots.size()
		if i < slots.size():
			nodes[i].global_position = slots[i]


## Corners of all tiles that touch the circle.
func _slots(tile: float, reach: float, centre: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var span := ceili(reach / tile) + 1
	var origin := Vector3(floorf(centre.x / tile), 0.0, floorf(centre.z / tile)) * tile
	for z in range(-span, span + 1):
		for x in range(-span, span + 1):
			var middle := Vector2((x + 0.5) * tile, (z + 0.5) * tile)
			if middle.length() < reach + tile * 0.75:
				out.append(origin + Vector3(x * tile, 0.0, z * tile))
	return out
