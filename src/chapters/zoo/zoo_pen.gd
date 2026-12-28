class_name ZooPen
extends Node3D
## One stage of the zoo: uneven ground, some rocks, and whatever the pen puts on it.

const SIZE := 110
const _STEP := 1.0
const _ROCK := Color(0.33, 0.32, 0.34)

var player: Player

var _noise := FastNoiseLite.new()
var _region := NavigationRegion3D.new()


func _init() -> void:
	_noise.seed = 4
	_noise.frequency = 0.03
	_noise.fractal_octaves = 3


func _ready() -> void:
	add_child(_region)
	_make_ground()
	build()


## Overridden by each pen.
func build() -> void:
	pass


func bake() -> void:
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.agent_radius = 0.75
	mesh.agent_height = 1.75
	mesh.agent_max_climb = 0.25
	mesh.cell_size = 0.25
	mesh.cell_height = 0.25
	# Finer detail puts vertices of the tilted rocks into one cell, and the map complains.
	mesh.detail_sample_max_error = 6.0
	_region.navigation_mesh = mesh
	_region.bake_navigation_mesh(false)


# --- Building ---


func ground_at(where: Vector3) -> Vector3:
	return Vector3(where.x, _height(where.x, where.z), where.z)


## Puts a scene on the ground, facing [param degrees].
func put(path: String, where: Vector3, degrees: float = 0.0) -> Node3D:
	var node: Node3D = (load(path) as PackedScene).instantiate()
	node.position = ground_at(where)
	node.rotation_degrees.y = degrees
	add_child(node)
	return node


func rock(where: Vector3, size: Vector3, degrees: float = 0.0) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	(mesh.mesh as BoxMesh).size = size
	mesh.material_override = _material(_ROCK)
	body.add_child(mesh)
	body.position = ground_at(where) + Vector3.UP * size.y * 0.4
	body.rotation_degrees = Vector3(randf_range(-6, 6), degrees, randf_range(-6, 6))
	body.set_meta(&"surface", &"rock")
	_region.add_child(body)


## A scatter of rocks of about a man's height, always the same ones.
func rocks(count: int, spread: float) -> void:
	seed(count)
	for index in count:
		var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(7.0, spread)
		var size := Vector3(randf_range(1.2, 3.2), randf_range(1.6, 2.8), randf_range(1.2, 2.6))
		rock(out + Vector3(0, 0, -8), size, randf() * 90.0)


## A lamp that creatures see by as well.
func lamp(where: Vector3, reach: float, colour: Color, shelters: bool = false) -> Node3D:
	var light := OmniLight3D.new()
	light.light_color = colour
	light.light_energy = 3.5
	light.omni_range = reach * 1.3
	light.shadow_enabled = true
	light.position = where
	var source := LightSource3D.new()
	source.radius = reach
	source.shelters = shelters
	source.flicker = 0.2 if shelters else 0.0
	light.add_child(source)
	add_child(light)
	return light


## A row of points as a way to walk.
func way(points: Array[Vector3]) -> Path3D:
	var path := Path3D.new()
	path.curve = Curve3D.new()
	for point in points:
		path.curve.add_point(ground_at(point))
	add_child(path)
	return path


func _make_ground() -> void:
	var count := SIZE + 1
	var heights := PackedFloat32Array()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in count:
		for column in count:
			var x := (column - SIZE * 0.5) * _STEP
			var z := (row - SIZE * 0.5) * _STEP
			heights.append(_height(x, z))
			surface.add_vertex(Vector3(x, _height(x, z), z))
	for row in SIZE:
		for column in SIZE:
			var corner := row * count + column
			for index: int in [
				corner, corner + 1, corner + count, corner + 1, corner + count + 1, corner + count
			]:
				surface.add_index(index)
	surface.generate_normals()
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var map := HeightMapShape3D.new()
	map.map_width = count
	map.map_depth = count
	map.map_data = heights
	shape.shape = map
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	mesh.material_override = _material(Color(0.3, 0.29, 0.3))
	body.add_child(mesh)
	_region.add_child(body)


func _height(x: float, z: float) -> float:
	return _noise.get_noise_2d(x, z) * 3.2


func _material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.95
	return material
