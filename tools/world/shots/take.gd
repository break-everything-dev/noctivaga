extends SceneTree
## Takes the beauty shots listed in shots.json, so that the look can be checked after any change.
##
## Usage: godot --path . --fixed-fps 24 --resolution 1280x720 \
##   --script res://tools/world/shots/take.gd \
##   -- OUT_DIR [--full] [--preset=high] [--file=shots.json] [id ...]
##
## Without a graphics card (Mesa's llvmpipe) stills are drafts: the same light and shapes without
## anti-aliasing, occlusion and fine shadows, several times faster. --full gives the real thing.
##
## A shot:
##   id, scene            the scene to open
##   eye, look            [x, metres above the ground, z]; "absolute": true for plain coordinates
##   chase                [x, z, yaw, pitch, distance]: instead of eye and look, the game's own
##                        view: a man at x, z facing yaw, seen over his right shoulder
##   fov                  vertical field of view in degrees (default 52, the game's own)
##   frames               frames to settle before the picture (default 6)
##   figure               [x, z, yaw] puts a man-sized stand-in there, for scale
##   set                  {"NodePath:property": value} applied before settling;
##                        "NodePath:@method": [arguments] calls a method
##   own_camera           true: the scene brings its own camera
##   note                 what to look for

const DEFAULT := "res://tools/world/shots/shots.json"
const DRAFT := {
	"msaa": 0,
	"fxaa": true,
	"anisotropy": 0,
	"ambient_occlusion": false,
	"indirect_light": false,
	"reflections": false,
	"volume_size": 40,
	"volume_depth": 40,
	"volume_filter": true,
	"positional_shadow_size": 2048,
	"directional_shadow_size": 1024,
	"soft_shadows": 0,
	"mist_sheets": 1,
	"lod_error": 3.0,
	"scatter_reach": 0.7,
	"scatter_density": 0.7,
	"particles": 0.6,
}

var _out: String
var _shots: Array = []
var _wanted: PackedStringArray = []
var _idle_frames := 0
var _scene: Node
var _scene_path := ""
var _scene_changed := false
var _pictures: Array[Image] = []


func _initialize() -> void:
	# Autoloads are only ready after this returns.
	_run.call_deferred()


## Quits by itself when a script error has stopped the run: a stuck renderer would otherwise
## sit in the shared queue and draw nothing useful for ever.
func _process(_delta: float) -> bool:
	_idle_frames += 1
	if _idle_frames > 240:
		push_error("no shot was finished in 240 frames, giving up")
		quit(1)
	return false


func _run() -> void:
	var file := DEFAULT
	var software := RenderingServer.get_video_adapter_name().contains("llvmpipe")
	if software and "--full" not in OS.get_cmdline_user_args():
		_change_preset(DRAFT)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--preset="):
			WorldQuality.use(self, arg.trim_prefix("--preset="))
		elif arg.begins_with("--q."):
			# For measuring: --q.msaa=0 changes one field of the preset in this run only.
			_change_preset(
				{arg.get_slice("=", 0).trim_prefix("--q."): str_to_var(arg.get_slice("=", 1))}
			)
		elif arg == "--full":
			continue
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
	for shot: Dictionary in _shots:
		if _wanted.is_empty() or shot["id"] in _wanted:
			await _take(shot)
			_idle_frames = 0
	_save_sheet()
	quit()


func _change_preset(fields: Dictionary) -> void:
	var preset := WorldQuality.current().duplicate() as QualityPreset
	for key: String in fields:
		preset.set(key, fields[key])
	WorldQuality.use_preset(self, preset)


func _take(shot: Dictionary) -> void:
	var scene := _stage(shot)
	var camera := Camera3D.new()
	camera.fov = shot.get("fov", 52.0)
	camera.near = 0.05
	camera.far = 6000.0
	root.add_child(camera)
	var figure: Node3D = null
	if not shot.get("own_camera", false):
		camera.make_current()
		if shot.has("chase"):
			_chase(shot)
		var plain: bool = shot.get("absolute", false)
		camera.global_position = _spot(shot["eye"], plain)
		var way := (_spot(shot["look"], plain) - camera.global_position).normalized()
		camera.look_at(
			camera.global_position + way, Vector3.UP if absf(way.y) < 0.99 else Vector3.BACK
		)
	if shot.has("figure"):
		var at: Array = shot["figure"]
		figure = _figure()
		root.add_child(figure)
		figure.global_position = _spot([at[0], 0.0, at[1]], false)
		figure.rotation.y = -deg_to_rad(float(at[2]))
	for key: String in shot.get("set", {}):
		_override(scene, key, shot["set"][key])
	await _expose(shot)
	camera.free()
	if figure:
		figure.free()


## The scene of a shot. Shots of the same scene that follow each other share one loading,
## unless one of them has changed something in it.
func _stage(shot: Dictionary) -> Node:
	if _scene == null or _scene_path != shot["scene"] or _scene_changed:
		if _scene:
			_scene.free()
		_scene_path = shot["scene"]
		_scene = (load(_scene_path) as PackedScene).instantiate()
		root.add_child(_scene)
	_scene_changed = shot.has("set")
	return _scene


func _expose(shot: Dictionary) -> void:
	var begun := Time.get_ticks_msec()
	var frames := int(shot.get("frames", 6))
	for i in frames:
		await process_frame
		if i == 1:
			# Shaders are compiled in the first frames; leave them out of the timing.
			begun = Time.get_ticks_msec()
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var path := _out.path_join(String(shot["id"]) + ".png")
	picture.save_png(path)
	picture.resize(picture.get_width() / 2, picture.get_height() / 2, Image.INTERPOLATE_LANCZOS)
	_pictures.append(picture)
	var draws := RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
	)
	var triangles := RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
	)
	var pace := (Time.get_ticks_msec() - begun) * 0.001 / maxi(frames - 2, 1)
	print("%s  %.1f s per frame, %d draws, %d k triangles" % [path, pace, draws, triangles / 1000])


## All pictures of the run on one sheet, three across, for a quick look.
func _save_sheet() -> void:
	if _pictures.size() < 2:
		return
	var cell := _pictures[0].get_size()
	var rows := ceili(_pictures.size() / 3.0)
	var sheet := Image.create(cell.x * 3, cell.y * rows, false, _pictures[0].get_format())
	for i in _pictures.size():
		sheet.blit_rect(_pictures[i], Rect2i(Vector2i.ZERO, cell), Vector2i(i % 3, i / 3) * cell)
	sheet.save_png(_out.path_join("sheet.png"))


## "Node/Path:property" or "Node/Path:property:part"; colours and vectors come as lists.
func _override(scene: Node, key: String, value: Variant) -> void:
	var path := key.get_slice(":", 0)
	var node := scene if path == "." else scene.get_node(path)
	var property := key.trim_prefix(path + ":")
	if property.begins_with("@"):
		node.callv(property.trim_prefix("@"), value)
		return
	var now: Variant = node.get_indexed(NodePath(property))
	if value is Array and now is Color:
		value = Color(value[0], value[1], value[2])
	elif value is Array and now is Vector3:
		value = Vector3(value[0], value[1], value[2])
	elif value is String and (value as String).begins_with("res://"):
		value = load(value)
	node.set_indexed(NodePath(property), value)


func _chase(shot: Dictionary) -> void:
	var c: Array = shot["chase"]
	var yaw := deg_to_rad(float(c[2]))
	var pitch := deg_to_rad(float(c[3]) if c.size() > 3 else 4.0)
	var distance := float(c[4]) if c.size() > 4 else 3.4
	var forward := Vector3(sin(yaw), 0.0, -cos(yaw))
	var side := Vector3(cos(yaw), 0.0, sin(yaw))
	var man := Vector3(c[0], 0.0, c[1])
	var region := Region.at(self, man)
	man.y = region.height_at(man) if region else 0.0
	var eye := man - forward * distance + side * 0.55 + Vector3.UP * (1.75 + sin(pitch) * distance)
	if region:
		eye.y = maxf(eye.y, region.height_at(eye) + 0.5)
	var look := eye + (forward * cos(pitch) + Vector3.DOWN * sin(pitch)) * 10.0
	shot["absolute"] = true
	shot["eye"] = [eye.x, eye.y, eye.z]
	shot["look"] = [look.x, look.y, look.z]
	shot["figure"] = [c[0], c[1], c[2]]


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
		[Vector3(0, 1.12, 0), 0.21, 0.72],
		[Vector3(0, 1.66, 0), 0.125, 0.27],
		[Vector3(0.11, 0.42, 0), 0.10, 0.86],
		[Vector3(-0.11, 0.42, 0), 0.10, 0.86],
		[Vector3(0.29, 1.08, 0), 0.07, 0.72],
		[Vector3(-0.29, 1.08, 0), 0.07, 0.72],
		[Vector3(0, 0.98, 0.14), 0.24, 0.95],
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
