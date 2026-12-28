extends GutTest
## The baked land must agree with itself: what the look-ups say, what physics feels, and what
## feet hear.

const VIGNETTE := "res://assets/regions/vignette/vignette.tscn"

var _region: Region


func before_all() -> void:
	_region = (load(VIGNETTE) as PackedScene).instantiate()
	add_child(_region)


func after_all() -> void:
	_region.free()


func test_physics_and_look_up_agree_on_the_height_of_the_ground() -> void:
	await wait_physics_frames(3)
	var space := _region.get_world_3d().direct_space_state
	var ground := _region.get_node(^"Ground/Collision") as GroundBody
	for at: Vector3 in _region.path_points(&"way"):
		var query := PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 60.0, at + Vector3.DOWN * 60.0, Layers.WORLD
		)
		var hit := space.intersect_ray(query)
		assert_false(hit.is_empty(), "no ground at %s" % at)
		if hit.get("collider") == ground:
			assert_almost_eq((hit["position"] as Vector3).y, _region.height_at(at), 0.12)


func test_every_surface_has_a_sound() -> void:
	var known: Array[StringName] = [
		&"ash", &"moss", &"rock", &"gravel", &"metal", &"water", &"grass"
	]
	var ground := _region.get_node(^"Ground/Collision") as GroundBody
	for x in range(-120, 121, 12):
		for z in range(-120, 121, 12):
			assert_has(known, Surface.of(ground, Vector3(x, 0, z)))


func test_markers_and_fires_stand_on_the_ground() -> void:
	for id: StringName in [&"south", &"north"]:
		var marker := _region.marker(id)
		assert_almost_eq(marker.global_position.y, _region.height_at(marker.global_position), 0.05)
	var fire := _region.get_node(^"Fires/fire_vignette") as FireHole
	assert_true(LightField.exposure_at(fire.seat().global_position + Vector3.UP) > 0.3)


func test_the_way_can_be_walked_on_the_navigation_map() -> void:
	var map := _region.get_world_3d().navigation_map
	var from := _region.marker(&"south").global_position
	var to := _region.marker(&"north").global_position
	# Worker threads build the map, in real time however fast the frames of a test go by.
	var way := PackedVector3Array()
	var begun := Time.get_ticks_msec()
	while way.size() < 3 and Time.get_ticks_msec() - begun < 30000:
		OS.delay_msec(20)
		await wait_physics_frames(1)
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			way = NavigationServer3D.map_get_path(map, from, to, true)
	assert_gt(way.size(), 2)
	if way.size() > 0:
		assert_almost_eq(way[way.size() - 1].distance_to(to), 0.0, 2.0)


func test_every_preset_exists_and_low_has_no_volumetric_fog() -> void:
	for id: String in ["low", "medium", "high", "ultra"]:
		assert_not_null(load(WorldQuality.FOLDER % id) as QualityPreset)
	assert_false((load(WorldQuality.FOLDER % "low") as QualityPreset).volumetric_fog)
