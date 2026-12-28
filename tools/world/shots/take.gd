extends SceneTree
## Takes the beauty shots listed in shots.json, so that the look can be checked again after any change.
##
## Usage: godot --path . --fixed-fps 24 --resolution 1280x720 --script res://tools/world/shots/take.gd -- OUT_DIR [--preset=high] [--file=shots.json] [id ...]
##
## A shot:
##   id, scene            the scene to open
##   eye, look            [x, height above the ground, z] in the region; "absolute": true for plain coordinates
##   fov                  vertical field of view in degrees (default 62)
##   frames               frames to settle before the picture (default 14)
##   figure               [x, z, yaw] puts a man-sized stand-in there, for scale
##   set                  {"NodePath:property": value} applied before settling; "@call" keys call a method
##   note                 what to look for

const DEFAULT := "res://tools/world/shots/shots.json"

var _out: String
var _shots: Array = []
var _wanted: PackedStringArray = []


func _initialize() -> void:
	var file := DEFAULT
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--preset="):
			WorldQuality._current = load(WorldQuality.FOLDER % arg.trim_prefix("--preset="))
		elif arg.begins_with("--file="):
			file = arg.trim_prefix("--file=")
		elif _out.is_empty():
			_out = arg
		else:
			_wanted.append(arg)
	if _out.is_empty():
		push_error("usage: -- OUT_DIR [id ...]")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_shots = JSON.parse_string(FileAccess.get_file_as_string(file))
	_run.call_deferred()


func _run() -> void:
	for shot: Dictionary in _shots:
		if _wanted.is_empty() or shot["id"] in _wanted:
			await _take(shot)
	quit()


func _take(shot: Dictionary) -> void:
	var scene := (load(shot["scene"]) as PackedScene).instantiate()
	root.add_child(scene)
	var camera := Camera3D.new()
	camera.fov = shot.get("fov", 62.0)
	camera.near = 0.05
	camera.far = 40000.0
	root.add_child(camera)
	camera.make_current()
	var plain: bool = shot.get("absolute", false)
	camera.global_position = _spot(shot["eye"], plain)
	var target := _spot(shot["look"], plain)
	camera.look_at(target, Vector3.UP if absf((target - camera.global_position).normalized().y) < 0.99 else Vector3.BACK)
	var figure: Node3D = null
	if shot.has("figure"):
		var at: Array = shot["figure"]
		figure = _figure()
		root.add_child(figure)
		figure.global_position = _spot([at[0], 0.0, at[1]], false)
		figure.rotation.y = -deg_to_rad(float(at[2]))
	for key: String in shot.get("set", {}):
		var value: Variant = shot["set"][key]
		var path := key.get_slice(":", 0)
		var node := scene if path == "." else scene.get_node(path)
		var property := key.get_slice(":", 1)
		if property.begins_with("@"):
			node.callv(property.trim_prefix("@"), value)
		else:
			node.set(property, load(value) if value is String and (value as String).begins_with("res://") else value)
	var begun := Time.get_ticks_msec()
	var frames := int(shot.get("frames", 14))
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var path := _out.path_join(String(shot["id"]) + ".png")
	picture.save_png(path)
	print("%s  %.1f s per frame, %d draws, %d k triangles" % [
		path, (Time.get_ticks_msec() - begun) * 0.001 / frames,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
	])
	scene.free()
	camera.free()
	if figure:
		figure.free()


func _spot(at: Array, plain: bool) -> Vector3:
	var point := Vector3(at[0], at[1], at[2])
	if not plain:
		var region := Region.at(self, point)
		if region:
			point.y += region.height_at(point)
	return point


## A plain man-sized shape. Replaced by the real Wanderer when his model exists.
func _figure() -> Node3D:
	var path := "res://assets/models/wanderer/wanderer.glb"
	if ResourceLoader.exists(path):
		var holder := Node3D.new()
		var model := (load(path) as PackedScene).instantiate() as Node3D
		model.rotation.y = PI
		holder.add_child(model)
		var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if player and player.has_animation("idle"):
			player.play("idle")
		return holder
	var figure := Node3D.new()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.10, 0.10, 0.11)
	dark.roughness = 0.5
	dark.metallic = 0.4
	for part: Array in [
		[Vector3(0, 1.12, 0), 0.21, 0.72], [Vector3(0, 1.66, 0), 0.125, 0.27],
		[Vector3(0.11, 0.42, 0), 0.10, 0.86], [Vector3(-0.11, 0.42, 0), 0.10, 0.86],
		[Vector3(0.29, 1.08, 0), 0.07, 0.72], [Vector3(-0.29, 1.08, 0), 0.07, 0.72], [Vector3(0, 0.98, 0.14), 0.24, 0.95],
	]:
		var capsule := CapsuleMesh.new()
		capsule.radius = part[1]
		capsule.height = maxf(part[2], part[1] * 2.0)
		var limb := MeshInstance3D.new()
		limb.mesh = capsule
		limb.position = part[0]
		limb.material_override = dark
		figure.add_child(limb)
	return figure
