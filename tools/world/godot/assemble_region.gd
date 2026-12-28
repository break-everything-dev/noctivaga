extends SceneTree
## Second half of the region builder: turns what bake_region.py wrote into Godot scenes.
##
## Usage: godot --headless --path . --script res://tools/world/godot/assemble_region.gd \
##   -- REGION_ID WORK_DIR [--no-nav]
##
## Writes assets/regions/<id>/:
##   <id>.tscn        the region: instance this one. Text, small, readable.
##   ground.scn       terrain chunks and collision
##   scatter.scn      MultiMeshes and rock colliders
##   navigation.scn   navigation meshes (tiles of 64 m)
##   *.res            height field, masks, material, look-up data

const CHUNK := 64
const COLLISION_TILE := 128
const FIRE_HOLE := "res://src/world/fire/fire_hole.tscn"
const BACKDROP := "res://src/world/materials/backdrop.tres"
const TERRAIN := "res://src/world/materials/terrain.gdshader"
const KIT := "res://data/world/scatter_kit.json"
const SCATTER := "res://assets/models/scatter/"
const CHUNK_MESH := "res://assets/models/terrain/chunk_64.res"
const LAYERS := "res://assets/textures/terrain/"

var _work: String
var _out: String
var _meta: Dictionary
var _size: Vector2i
var _heights: PackedFloat32Array
var _kit: Dictionary
var _data: RegionData


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: -- REGION_ID WORK_DIR [--no-nav]")
		quit(1)
		return
	_run(args[0], args[1].path_join(args[0]), "--no-nav" not in args)


func _run(id: String, work: String, with_nav: bool) -> void:
	_work = work
	_out = "res://assets/regions/%s/" % id
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	_meta = JSON.parse_string(FileAccess.get_file_as_string(work.path_join("meta.json")))
	_kit = JSON.parse_string(FileAccess.get_file_as_string(KIT))["items"]
	_size = Vector2i(int(_meta["size"][0]), int(_meta["size"][1]))
	_heights = _bytes("height.f32").to_float32_array()

	var data := _region_data()
	_data = data
	var material := _material()
	_save_scene(_ground(material), "ground.scn")
	_save_scene(_scatter(), "scatter.scn")
	if with_nav:
		_save_scene(_navigation(), "navigation.scn")
	_save_scene(_region(id, data, material, with_nav), id + ".tscn")
	print("assembled ", _out)
	quit()


func _bytes(file: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(_work.path_join(file))


func _save(resource: Resource, file: String) -> Resource:
	var path := _out + file
	var error := ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("%s: %s" % [path, error_string(error)])
	resource.take_over_path(path)
	return resource


func _save_scene(root: Node, file: String) -> void:
	_adopt(root, root)
	var scene := PackedScene.new()
	scene.pack(root)
	_save(scene, file)
	root.free()


## Everything built here belongs to the scene, except the insides of instanced scenes.
func _adopt(node: Node, owner: Node) -> void:
	for child in node.get_children():
		child.owner = owner
		if child.scene_file_path.is_empty():
			_adopt(child, owner)


# ---- data ----------------------------------------------------------------------------------


func _region_data() -> RegionData:
	var data := RegionData.new()
	data.size = _size
	data.heights = _heights
	data.surfaces = _bytes("surface.u8")
	data.covers = _bytes("cover.u8")
	for id: String in _meta["paths"]:
		var points := PackedVector3Array()
		for p: Array in _meta["paths"][id]:
			points.append(Vector3(p[0], p[2], p[1]))
		data.paths[StringName(id)] = points
	return _save(data, "data.res") as RegionData


func _texture(file: String, format: Image.Format, mipmaps: bool) -> Texture2D:
	var image := Image.create_from_data(_size.x + 1, _size.y + 1, false, format, _bytes(file))
	if mipmaps:
		image.generate_mipmaps()
	return _save(ImageTexture.create_from_image(image), file.get_basename() + ".res") as Texture2D


func _material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(_meta["ground_shader"] if _meta["ground_shader"] else TERRAIN)
	material.set_shader_parameter(&"height_map", _texture("height.f32", Image.FORMAT_RF, false))
	material.set_shader_parameter(&"shape_map", _texture("shape.rgba", Image.FORMAT_RGBA8, true))
	material.set_shader_parameter(
		&"control_a", _texture("control_a.rgba", Image.FORMAT_RGBA8, true)
	)
	material.set_shader_parameter(
		&"control_b", _texture("control_b.rgba", Image.FORMAT_RGBA8, true)
	)
	material.set_shader_parameter(&"layers_albedo", load(LAYERS + "layers_albedo.webp"))
	material.set_shader_parameter(&"layers_normal", load(LAYERS + "layers_normal.webp"))
	material.set_shader_parameter(&"region_origin", Vector2(_size) * -0.5)
	material.set_shader_parameter(&"region_cells", Vector2(_size))
	return _save(material, "ground_material.tres") as ShaderMaterial


func _height(x: int, z: int) -> float:
	return _heights[z * (_size.x + 1) + x]


# ---- ground --------------------------------------------------------------------------------


func _ground(material: ShaderMaterial) -> Node3D:
	var root := Node3D.new()
	root.name = "Ground"
	var mesh: Mesh = load(CHUNK_MESH)
	for cz in _size.y / CHUNK:
		for cx in _size.x / CHUNK:
			var low := INF
			var high := -INF
			for z in CHUNK + 1:
				for x in CHUNK + 1:
					var h := _height(cx * CHUNK + x, cz * CHUNK + z)
					low = minf(low, h)
					high = maxf(high, h)
			var chunk := MeshInstance3D.new()
			chunk.name = "Chunk_%d_%d" % [cx, cz]
			chunk.mesh = mesh
			chunk.material_override = material
			chunk.position = Vector3(cx * CHUNK - _size.x * 0.5, 0.0, cz * CHUNK - _size.y * 0.5)
			chunk.custom_aabb = AABB(
				Vector3(0, low - 3.0, 0), Vector3(CHUNK, high - low + 3.0, CHUNK)
			)
			chunk.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			root.add_child(chunk)
	root.add_child(_collision())
	return root


func _collision() -> StaticBody3D:
	var body := GroundBody.new()
	body.data = _data
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	# Square tiles, because Jolt only has a fast path for square height fields.
	var tile := (
		COLLISION_TILE if _size.x % COLLISION_TILE == 0 and _size.y % COLLISION_TILE == 0 else CHUNK
	)
	for tz in _size.y / tile:
		for tx in _size.x / tile:
			var samples := PackedFloat32Array()
			samples.resize((tile + 1) * (tile + 1))
			for z in tile + 1:
				for x in tile + 1:
					samples[z * (tile + 1) + x] = _height(tx * tile + x, tz * tile + z)
			var shape := HeightMapShape3D.new()
			shape.map_width = tile + 1
			shape.map_depth = tile + 1
			shape.map_data = samples
			var node := CollisionShape3D.new()
			node.name = "Tile_%d_%d" % [tx, tz]
			node.shape = shape
			node.position = Vector3(
				(tx + 0.5) * tile - _size.x * 0.5, 0.0, (tz + 0.5) * tile - _size.y * 0.5
			)
			body.add_child(node)
	return body


# ---- scatter -------------------------------------------------------------------------------


func _scatter() -> Node3D:
	var root := Node3D.new()
	root.name = "Scatter"
	root.set_script(load("res://src/world/region/scatter_field.gd"))
	var bodies: Dictionary[Vector2i, StaticBody3D] = {}
	for item: String in _meta["scatter"]:
		var spec: Dictionary = _kit[item]
		var rows := _bytes("scatter_%s.f32" % item).to_float32_array()
		var cell := int(spec.get("cell", 64))
		var tiles: Dictionary[Vector2i, Array] = {}
		for i in range(0, rows.size(), 9):
			var at := Vector3(rows[i], rows[i + 1], rows[i + 2])
			var key := Vector2i(
				floori((at.x + _size.x * 0.5) / cell), floori((at.z + _size.y * 0.5) / cell)
			)
			var up := Vector3(rows[i + 3], rows[i + 4], rows[i + 5]).normalized()
			var turn := Basis(Vector3.UP, rows[i + 6])
			var lean := Basis(Quaternion(Vector3.UP, up))
			var placed := Transform3D((lean * turn).scaled(Vector3.ONE * rows[i + 7]), at)
			if not tiles.has(key):
				tiles[key] = []
			tiles[key].append(placed)
			if spec.get("solid", false) and float(spec["radius"]) * rows[i + 7] > 0.3:
				_solid(root, bodies, item, spec, placed)
		for key: Vector2i in tiles:
			_tile(root, item, spec, key, cell, tiles[key])
	return root


func _tile(
	root: Node3D, item: String, spec: Dictionary, key: Vector2i, cell: int, placed: Array
) -> void:
	var centre := Vector3(
		(key.x + 0.5) * cell - _size.x * 0.5,
		(placed[0] as Transform3D).origin.y,
		(key.y + 0.5) * cell - _size.y * 0.5
	)
	var mesh_name: String = spec.get("mesh", item)
	var near := float(spec.get("near", 0.0))
	var far := float(spec["far"])
	var has_far := spec.has("far_mesh")
	_multimesh(
		root,
		"%s_%d_%d" % [item, key.x, key.y],
		mesh_name,
		centre,
		placed,
		0.0,
		near if has_far else far,
		spec
	)
	if has_far:
		_multimesh(
			root,
			"%s_far_%d_%d" % [item, key.x, key.y],
			spec["far_mesh"],
			centre,
			placed,
			near,
			far,
			spec
		)


func _multimesh(
	root: Node3D,
	title: String,
	mesh: String,
	centre: Vector3,
	placed: Array,
	from: float,
	to: float,
	spec: Dictionary
) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = load(String(spec.get("folder", SCATTER)) + mesh + ".res")
	var offset := Transform3D(Basis(), -centre)
	var moved: Array[Transform3D] = []
	for each: Transform3D in placed:
		moved.append(offset * each)
	_fill(multi, moved)
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = multi
	node.position = centre
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.layers = RenderLayers.WORLD if spec.get("solid", false) else RenderLayers.GROWTH
	# Distances are measured to the middle of the tile, so allow for its half diagonal.
	var half := float(spec.get("cell", 64)) * 0.5
	node.visibility_range_begin = from + half if from > 0.0 else 0.0
	node.visibility_range_begin_margin = 3.0 if from > 0.0 else 0.0
	node.visibility_range_end = to + half
	node.visibility_range_end_margin = 3.0
	if not spec.get("shadow", true) or from > 0.0:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if spec.get("density_scaled", false):
		node.add_to_group(&"thinnable", true)
	root.add_child(node)


## Writes the raw buffer: without a screen Godot has a stand-in renderer, which forgets
## transforms that are set one by one.
func _fill(multi: MultiMesh, placed: Array[Transform3D]) -> void:
	var buffer := PackedFloat32Array()
	buffer.resize(placed.size() * 12)
	var box := AABB()
	var body := multi.mesh.get_aabb()
	for i in placed.size():
		var t := placed[i]
		var at := i * 12
		for row in 3:
			buffer[at + row * 4] = t.basis.x[row]
			buffer[at + row * 4 + 1] = t.basis.y[row]
			buffer[at + row * 4 + 2] = t.basis.z[row]
			buffer[at + row * 4 + 3] = t.origin[row]
		box = t * body if i == 0 else box.merge(t * body)
	multi.instance_count = placed.size()
	multi.buffer = buffer
	multi.custom_aabb = box


func _solid(
	root: Node3D,
	bodies: Dictionary[Vector2i, StaticBody3D],
	item: String,
	spec: Dictionary,
	placed: Transform3D
) -> void:
	var key := Vector2i(floori(placed.origin.x / CHUNK), floori(placed.origin.z / CHUNK))
	if not bodies.has(key):
		var body := StaticBody3D.new()
		body.name = "Stones_%d_%d" % [key.x, key.y]
		body.collision_layer = 1
		body.collision_mask = 0
		body.add_to_group(&"stone", true)
		root.add_child(body)
		bodies[key] = body
	var mesh_name: String = spec.get("mesh", item)
	var folder: String = spec.get("folder", SCATTER)
	var path := folder + "shapes/%s.res" % mesh_name
	if not ResourceLoader.exists(path):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		var hull := (load(folder + mesh_name + ".res") as Mesh).create_convex_shape(true, true)
		ResourceSaver.save(hull, path, ResourceSaver.FLAG_COMPRESS)
	var node := CollisionShape3D.new()
	node.shape = load(path)
	node.transform = placed
	node.name = "%s_%d" % [item, bodies[key].get_child_count()]
	bodies[key].add_child(node)


# ---- the region scene ----------------------------------------------------------------------


func _region(id: String, data: RegionData, material: ShaderMaterial, with_nav: bool) -> Region:
	var root := Region.new()
	root.name = id.to_pascal_case()
	root.region_id = StringName(id)
	root.data = data
	root.add_child(_instance(_out + "ground.scn"))
	root.add_child(_instance(_out + "scatter.scn"))
	if with_nav:
		root.add_child(_instance(_out + "navigation.scn"))
	if _meta["backdrop"]:
		root.add_child(_backdrop(material))
		_far_teeth(root.get_node("Backdrop"))
	var fires := _group(root, "Fires")
	for entry: Dictionary in _meta["fire_holes"]:
		var fire := _instance(FIRE_HOLE) as Node3D
		fire.name = entry["id"]
		fire.set(&"radius", float(entry.get("radius", 13.0)))
		fire.set(&"lit", entry.get("lit", true))
		_place(fire, entry)
		fires.add_child(fire)
	var pieces := _group(root, "SetPieces")
	for entry: Dictionary in _meta["set_pieces"]:
		var piece := _instance(entry["scene"]) as Node3D
		piece.name = entry.get("id", String(entry["scene"]).get_file().get_basename())
		_place(piece, entry)
		for key: String in entry.get("props", {}):
			piece.set(key, entry["props"][key])
		pieces.add_child(piece, true)
	var markers := _group(root, "Markers")
	for entry: Dictionary in _meta["markers"]:
		var marker := Marker3D.new()
		marker.name = entry["id"]
		_place(marker, entry)
		markers.add_child(marker)
	var paths := _group(root, "Paths")
	for path_id: StringName in data.paths:
		var curve := Curve3D.new()
		var points := data.paths[path_id]
		for i in range(0, points.size(), 3):
			curve.add_point(points[i])
		var path := Path3D.new()
		path.name = path_id
		path.curve = curve
		paths.add_child(path)
	if _meta["mood"]:
		var sky := _instance("res://src/world/sky/night_sky.tscn")
		sky.set(&"mood", load(_meta["mood"]))
		root.add_child(sky)
	return root


func _group(root: Node, title: String) -> Node3D:
	var node := Node3D.new()
	node.name = title
	root.add_child(node)
	return node


func _instance(path: String) -> Node:
	return (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)


func _place(node: Node3D, entry: Dictionary) -> void:
	var height := float(entry["y"]) + float(entry.get("lift", 0.0))
	if entry.has("height"):
		height = float(entry["height"])
	node.position = Vector3(entry["at"][0], height, entry["at"][1])
	node.rotation.y = -deg_to_rad(float(entry.get("yaw", 0.0)))
	if entry.has("scale"):
		node.scale = Vector3.ONE * float(entry["scale"])


func _backdrop(_material_near: ShaderMaterial) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := _bytes("backdrop_pos.f32").to_vector3_array()
	var away := _bytes("backdrop_away.f32").to_float32_array()
	var colours := PackedColorArray()
	for value in away:
		colours.append(Color(value, 0, 0))
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = _bytes("backdrop_tri.i32").to_int32_array()
	var tool := SurfaceTool.new()
	tool.create_from_arrays(arrays)
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.name = "Backdrop"
	node.mesh = (
		_save(tool.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES), "backdrop.res") as Mesh
	)
	node.material_override = load(_backdrop_material())
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _backdrop_material() -> String:
	return _meta["backdrop_material"] if _meta["backdrop_material"] else BACKDROP


func _far_teeth(parent: Node) -> void:
	var rows := _bytes("backdrop_teeth.f32").to_float32_array()
	if rows.is_empty():
		return
	for kind in 3:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = load(SCATTER + ["tooth_a", "tooth_c", "basalt_b"][kind] + ".res")
		var placed: Array[Transform3D] = []
		for i in range(0, rows.size(), 9):
			if (i / 9) % 3 != kind:
				continue
			var up := Vector3(rows[i + 3], rows[i + 4], rows[i + 5]).normalized()
			var basis := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rows[i + 6])
			placed.append(
				Transform3D(
					basis.scaled(Vector3.ONE * rows[i + 7]),
					Vector3(rows[i], rows[i + 1], rows[i + 2])
				)
			)
		_fill(multi, placed)
		var node := MultiMeshInstance3D.new()
		node.name = "Teeth%d" % kind
		node.multimesh = multi
		node.material_override = load(_backdrop_material())
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)


# ---- navigation ----------------------------------------------------------------------------


func _navigation() -> Node3D:
	var root := Node3D.new()
	root.name = "Navigation"
	var wanted: Dictionary = _meta["navigation"]
	if wanted.get("player", true):
		_nav_set(root, "Walk", 0.5, 2.0, 0.5, 40.0, 1.0)
	if wanted.get("giant", false):
		_nav_set(root, "Giant", 2.0, 6.5, 1.0, 34.0, 1.6)
	return root


func _nav_set(
	root: Node3D,
	title: String,
	radius: float,
	tall: float,
	climb: float,
	slope: float,
	stone: float
) -> void:
	var holder := Node3D.new()
	holder.name = title
	holder.set_script(load("res://src/world/region/nav_layer.gd"))
	holder.set(&"giant", title == "Giant")
	root.add_child(holder)
	var stones: Array[Vector3] = []
	for item: String in _meta["scatter"]:
		var spec: Dictionary = _kit[item]
		if not spec.get("solid", false):
			continue
		var rows := _bytes("scatter_%s.f32" % item).to_float32_array()
		for i in range(0, rows.size(), 9):
			var reach := float(spec["radius"]) * rows[i + 7]
			# Giants step over what a man has to walk round.
			if reach > 0.3 * stone * stone:
				stones.append(Vector3(rows[i], rows[i + 2], reach))
	var tile := CHUNK
	var margin := 4
	for tz in _size.y / tile:
		for tx in _size.x / tile:
			var mesh := NavigationMesh.new()
			mesh.cell_size = 0.25
			mesh.cell_height = 0.25
			mesh.agent_radius = radius
			mesh.agent_height = tall
			mesh.agent_max_climb = climb
			mesh.agent_max_slope = slope
			mesh.region_min_size = 24.0
			mesh.edge_max_error = 1.4
			mesh.border_size = 3.0
			var low := Vector3(tx * tile - _size.x * 0.5, -2000.0, tz * tile - _size.y * 0.5)
			mesh.filter_baking_aabb = AABB(
				low - Vector3(3, 0, 3), Vector3(tile + 6, 4000.0, tile + 6)
			)
			var source := NavigationMeshSourceGeometryData3D.new()
			source.add_faces(
				_faces(tx * tile - margin, tz * tile - margin, tile + margin * 2),
				Transform3D.IDENTITY
			)
			for s in stones:
				if (
					s.x < low.x - 8
					or s.x > low.x + tile + 8
					or s.y < low.z - 8
					or s.y > low.z + tile + 8
				):
					continue
				var ring := PackedVector3Array()
				for k in 8:
					ring.append(
						Vector3(
							s.x + cos(k * TAU / 8) * s.z * 0.85,
							0,
							s.y + sin(k * TAU / 8) * s.z * 0.85
						)
					)
				var base := _heights[
					clampi(roundi(s.y + _size.y * 0.5), 0, _size.y) * (_size.x + 1)
					+ clampi(roundi(s.x + _size.x * 0.5), 0, _size.x)
				]
				source.add_projected_obstruction(ring, base - 4.0, 9.0, false)
			NavigationServer3D.bake_from_source_geometry_data(mesh, source)
			if mesh.get_polygon_count() == 0:
				continue
			# These only matter while baking.
			mesh.filter_baking_aabb = AABB()
			var node := NavigationRegion3D.new()
			node.name = "Tile_%d_%d" % [tx, tz]
			node.navigation_mesh = mesh
			holder.add_child(node)


func _faces(x0: int, z0: int, side: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var half := Vector2(_size) * 0.5
	for z in range(maxi(z0, 0), mini(z0 + side, _size.y)):
		for x in range(maxi(x0, 0), mini(x0 + side, _size.x)):
			var a := Vector3(x - half.x, _height(x, z), z - half.y)
			var b := Vector3(x + 1 - half.x, _height(x + 1, z), z - half.y)
			var c := Vector3(x - half.x, _height(x, z + 1), z + 1 - half.y)
			var d := Vector3(x + 1 - half.x, _height(x + 1, z + 1), z + 1 - half.y)
			out.append_array([a, b, c, b, d, c])
	return out
