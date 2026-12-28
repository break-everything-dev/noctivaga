extends SceneTree
## Renders imported models the way the player meets them: from behind, against fire and fog.
##
##   godot --path . --script tools/art/preview.gd -- --out=DIR --model=wanderer --shots=idle:0.0,walk:0.3
##        [--prop=diskos] [--yaw=215] [--dist=3.4] [--height=1.5] [--aim=1.0] [--fov=50] [--light=fire|clay]
##
## Or a contact sheet, one picture of many views, jobs separated by commas:
##        --sheet=NAME.png --cell=480x540 --jobs=naani|idle|1.0|20|2.4|1.4|1.0,tower_room||0|180|6|1.7|2.4
##        (what|clip|seconds|yaw|distance|camera height|height looked at; props are found by name)
##
## Yaw 0 looks at the face, 180 at the back. With --model=wanderer the Diskos is put in his hand.

const _HELD := {"wanderer": "diskos", "watchman": "diskos"}

var _options := {
	"out": "captures", "model": "", "prop": "", "shots": "idle:0", "yaw": "215", "dist": "3.4",
	"height": "1.5", "aim": "1.0", "fov": "50", "light": "fire",
	"sheet": "", "jobs": "", "cell": "480x540", "columns": "4", "hide": "",
}


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			_options[pair[0]] = pair[1]
	_run.call_deferred()


func _run() -> void:
	if _options.sheet != "":
		await _sheet()
		quit()
		return
	var stage := Node3D.new()
	root.add_child(stage)
	_light(stage)
	var subject: Node3D
	if _options.model != "":
		subject = _load("res://assets/models/%s/%s.glb" % [_options.model, _options.model])
	else:
		subject = _load("res://assets/models/props/%s.glb" % _options.prop)
	stage.add_child(subject)
	var clips := subject.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _HELD.has(_options.model):
		_put_in_hand(subject, _HELD[_options.model])
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.fov = float(_options.fov)
	var turn := deg_to_rad(float(_options.yaw))
	var aim := Vector3(0, float(_options.aim), 0)
	var away := Vector3(sin(turn), 0, cos(turn)) * float(_options.dist)
	camera.look_at_from_position(Vector3(0, float(_options.height), 0) + away, aim)
	DirAccess.make_dir_recursive_absolute(_options.out)
	for shot: String in _options.shots.split(","):
		var parts := shot.split(":")
		if clips != null and clips.has_animation(parts[0]):
			clips.play(parts[0])
			clips.seek(float(parts[1]) if parts.size() > 1 else 0.0, true)
			clips.pause()
		for frame in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var name := "%s_%s.png" % [_options.model + _options.prop, shot.replace(":", "_")]
		root.get_texture().get_image().save_png(_options.out.path_join(name))
	quit()


func _sheet() -> void:
	var size := Vector2i(int(_options.cell.get_slice("x", 0)), int(_options.cell.get_slice("x", 1)))
	root.size = size
	var jobs: PackedStringArray = _options.jobs.split(",")
	var columns := mini(int(_options.columns), jobs.size())
	var sheet := Image.create(size.x * columns, size.y * ceili(jobs.size() / float(columns)), false, Image.FORMAT_RGB8)
	for index in jobs.size():
		var picture := await _picture(jobs[index].split("|"))
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(size.x, size.y)
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, size), Vector2i(index % columns, index / columns) * size)
	DirAccess.make_dir_recursive_absolute(_options.out)
	sheet.save_png(_options.out.path_join(_options.sheet))


func _picture(job: PackedStringArray) -> Image:
	var stage := Node3D.new()
	root.add_child(stage)
	_options.yaw = job[3]
	_light(stage)
	var path := "res://assets/models/%s/%s.glb" % [job[0], job[0]]
	if not ResourceLoader.exists(path):
		path = "res://assets/models/props/%s.glb" % job[0]
	var subject := _load(path)
	stage.add_child(subject)
	for mesh: Node3D in subject.find_children("*", "MeshInstance3D", true, false):
		if _options.hide != "" and mesh.name.ends_with(_options.hide):
			mesh.hide()
	if _HELD.has(job[0]):
		_put_in_hand(subject, _HELD[job[0]])
	var clips := subject.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if clips != null and clips.has_animation(job[1]):
		clips.play(job[1])
		clips.seek(float(job[2]), true)
		clips.pause()
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.fov = float(_options.fov)
	camera.far = 400.0
	var turn := deg_to_rad(float(job[3]))
	var away := Vector3(sin(turn), 0, cos(turn)) * float(job[4])
	camera.look_at_from_position(away + Vector3(0, float(job[5]), 0), Vector3(0, float(job[6]), 0))
	camera.current = true
	for frame in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	stage.free()
	return picture


func _load(path: String) -> Node3D:
	return (load(path) as PackedScene).instantiate() as Node3D


func _put_in_hand(subject: Node3D, prop: String) -> void:
	var skeleton := subject.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hand := BoneAttachment3D.new()
	hand.bone_name = "hand_r"
	skeleton.add_child(hand)
	hand.add_child(_load("res://assets/models/props/%s.glb" % prop))


func _light(stage: Node3D) -> void:
	var world := WorldEnvironment.new()
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.tonemap_mode = Environment.TONE_MAPPER_AGX
	sky.glow_enabled = true
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment = sky
	stage.add_child(world)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(60, 60)
	var ash := StandardMaterial3D.new()
	ash.albedo_color = Color(0.05, 0.047, 0.045)
	ash.roughness = 0.95
	floor_mesh.material_override = ash
	stage.add_child(floor_mesh)
	if _options.light == "clay":
		sky.background_color = Color(0.32, 0.34, 0.37)
		sky.ambient_light_color = Color(0.6, 0.65, 0.7)
		sky.ambient_light_energy = 0.7
		var key := DirectionalLight3D.new()
		key.rotation_degrees = Vector3(-40, float(_options.yaw) + 35, 0)
		key.light_energy = 1.05
		key.shadow_enabled = true
		stage.add_child(key)
		return
	sky.background_color = Color(0.012, 0.014, 0.019)
	sky.ambient_light_color = Color(0.35, 0.45, 0.62)
	sky.ambient_light_energy = 0.16
	sky.fog_enabled = true
	sky.fog_light_color = Color(0.10, 0.075, 0.065)
	sky.fog_density = 0.035
	# The fire lies beyond him, a little to one side of the camera's line.
	var turn := deg_to_rad(float(_options.yaw))
	var ahead := -Vector3(sin(turn), 0, cos(turn))
	var fire := OmniLight3D.new()
	fire.position = ahead * 2.6 + ahead.cross(Vector3.UP) * 1.5 + Vector3(0, 0.5, 0)
	fire.light_color = Color(1.0, 0.42, 0.14)
	fire.light_energy = 9.0
	fire.omni_range = 14.0
	fire.shadow_enabled = true
	stage.add_child(fire)
	var ember := MeshInstance3D.new()
	ember.mesh = SphereMesh.new()
	(ember.mesh as SphereMesh).radius = 0.12
	(ember.mesh as SphereMesh).height = 0.24
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(3.0, 1.1, 0.3)
	ember.material_override = hot
	ember.position = ahead * 9.0 + Vector3(0, 0.1, 0) + ahead.cross(Vector3.UP) * 3.0
	stage.add_child(ember)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-55, float(_options.yaw) - 40, 0)
	moon.light_color = Color(0.55, 0.68, 0.95)
	moon.light_energy = 0.22
	stage.add_child(moon)
