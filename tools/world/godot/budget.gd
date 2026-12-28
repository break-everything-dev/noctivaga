extends SceneTree
## Estimates what a region costs to draw, walking its paths and looking ahead. No screen needed.
##
## Usage: godot --headless --path . --script res://tools/world/godot/budget.gd -- [region ...]
##
## Every 32 m along each path it counts what a 52 degree camera (16:9) would see, for each
## preset: triangles of the main view, draw calls, and lights in reach that cast shadows. The
## worst place is printed. Shadows add about 60 to 90 per cent of the triangles on High.
## Limits from docs/ARCHITECTURE.md: 2 M triangles, 2500 draws, 6 shadowed lights.

const PRESETS: Array[String] = ["low", "medium", "high", "ultra"]
const STEP := 32.0
## Half of the horizontal view, with a margin for turning the head.
const HALF_VIEW := deg_to_rad(44.0)
const CHUNK_TRIANGLES := 8448


func _initialize() -> void:
	_run.call_deferred()


## A script error must not leave the engine idling for ever.
func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 600000:
		push_error("still not done after ten minutes, giving up")
		quit(1)
	return false


func _run() -> void:
	var wanted := OS.get_cmdline_user_args()
	if wanted.is_empty():
		wanted = DirAccess.get_directories_at("res://assets/regions")
	for id in wanted:
		if not ResourceLoader.exists("res://assets/regions/%s/%s.tscn" % [id, id]):
			print("\nno baked region is called ", id)
			continue
		var region := (
			(load("res://assets/regions/%s/%s.tscn" % [id, id]) as PackedScene).instantiate()
		)
		root.add_child(region)
		await process_frame
		_measure(id, region as Region)
		region.free()
	print("\nTextures, compressed, on the graphics card:")
	print("  terrain layers 16.0 MB, rocks 14 x 1.3 MB, sprigs and leaves 1.6 MB")
	print("  per region: height, shape and masks, 16 bytes per square metre plus mipmaps")
	quit()


func _measure(id: String, region: Region) -> void:
	print("\n%s (%d x %d m)" % [id, region.data.size.x, region.data.size.y])
	for preset_id in PRESETS:
		var preset: QualityPreset = load(WorldQuality.FOLDER % preset_id)
		var worst := {"triangles": 0, "draws": 0, "lights": 0, "at": Vector3.ZERO}
		for path: StringName in region.data.paths:
			var points := region.path_points(path)
			for i in range(0, points.size() - 2, maxi(int(STEP / 4.0), 1)):
				var ahead := points[mini(i + 4, points.size() - 1)] - points[i]
				for way: Vector3 in [ahead, -ahead]:
					var cost := _cost(region, points[i], way, preset)
					if cost["triangles"] > worst["triangles"]:
						worst = cost
		print(
			(
				"  %-7s %5d k triangles, %4d draws, %d shadowed lights, worst at %d, %d"
				% [
					preset_id,
					worst["triangles"] / 1000,
					worst["draws"],
					worst["lights"],
					worst["at"].x,
					worst["at"].z
				]
			)
		)


func _cost(region: Region, eye: Vector3, way: Vector3, preset: QualityPreset) -> Dictionary:
	var triangles := 0
	var draws := 0
	way = way.slide(Vector3.UP).normalized()
	for node: GeometryInstance3D in region.find_children("*", "GeometryInstance3D", true, false):
		var middle := node.global_position
		var size := 64.0
		if node is MultiMeshInstance3D:
			size = (node as MultiMeshInstance3D).multimesh.custom_aabb.size.length()
		elif node.name.begins_with("Chunk"):
			middle += Vector3(32, 0, 32)
			size = 90.0
		var to := (middle - eye).slide(Vector3.UP)
		var away := to.length()
		if away > size * 0.6 and to.angle_to(way) > HALF_VIEW + atan(size * 0.5 / away):
			continue
		var far := node.visibility_range_end * preset.scatter_reach
		if away < node.visibility_range_begin * preset.scatter_reach or (far > 0.0 and away > far):
			continue
		draws += 1
		triangles += _triangles(node, maxf(away - size * 0.5, 0.0), preset)
	var lights := 0
	for light: Light3D in region.find_children("*", "OmniLight3D", true, false):
		var reach := 9.0 * preset.shadowed_lights
		if light.shadow_enabled and light.global_position.distance_to(eye) < reach:
			lights += 1
	return {"triangles": triangles, "draws": draws, "lights": lights, "at": eye}


func _triangles(node: GeometryInstance3D, near: float, preset: QualityPreset) -> int:
	if node.name.begins_with("Chunk"):
		# The four coarser grids have a quarter of the triangles each.
		var error := near * preset.lod_error / 1100.0
		var level := 0
		for limit: float in [0.07, 0.26, 0.8, 2.2]:
			level += 1 if error > limit else 0
		return CHUNK_TRIANGLES >> (2 * level)
	if node is MultiMeshInstance3D:
		var multi := (node as MultiMeshInstance3D).multimesh
		var count := multi.instance_count
		if node.is_in_group(&"thinnable"):
			count = roundi(count * preset.scatter_density)
		# Generated LODs roughly halve every 20 m for metre-sized stones.
		var thin := clampf(20.0 * preset.scatter_reach / maxf(near, 20.0), 0.08, 1.0)
		return int(
			count * _faces(multi.mesh) * (thin if multi.mesh.get_faces().size() > 900 else 1.0)
		)
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		return _faces((node as MeshInstance3D).mesh)
	return 0


func _faces(mesh: Mesh) -> int:
	if not mesh.has_meta(&"triangles"):
		mesh.set_meta(&"triangles", mesh.get_faces().size() / 3)
	return mesh.get_meta(&"triangles")
