extends SceneTree
## Pictures of a face doing what the game asks of it, through the same component that the game uses.
##
##   godot --path . --fixed-fps 30 --script tools/art/faces.gd -- --out=PICTURE.png
##        --model=mirdath[,naani] [--states=calm,smile:0.5,smile:1,worry:1,jaw:1,left,right]
##        [--say=LINE_ID --smile=0.4] [--yaw=20] [--cell=420x480] [--fov=16] [--height=0] [--down=0.035]
##        [--dist=1.2] [--clip=idle] [--light=soft|sun|fire] [--rim=1]
##
## One row for each model. --model also takes the path of a .glb that is not imported. With --say
## the row shows eight moments of one spoken line instead of the states.

const _FACE := "res://src/core/face/face.gd"
const _RIM := "res://src/core/look/rim.tres"
const _MOMENTS := 8

var _options := {
	"out": "face.png",
	"model": "mirdath",
	"states": "calm,smile:0.5,smile:1,jaw:1,left",
	"say": "",
	"yaw": "20",
	"cell": "420x480",
	"fov": "16",
	"height": "0",
	"dist": "1.2",
	"clip": "idle",
	"light": "soft",
	"down": "0.035",
	"rim": "1", "smile": "0.4",
}


## Holds the jaw open, whatever is said.
class Yawn:
	extends SkeletonModifier3D
	var degrees := 0.0

	func _process_modification_with_delta(_delta: float) -> void:
		var skeleton := get_skeleton()
		var bone := skeleton.find_bone(&"jaw")
		if degrees > 0.0 and bone >= 0:
			var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(
				bone, rest * Quaternion(Vector3.RIGHT, deg_to_rad(degrees))
			)


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			_options[pair[0]] = pair[1]
	_run.call_deferred()


func _run() -> void:
	var size := Vector2i(int(_options.cell.get_slice("x", 0)), int(_options.cell.get_slice("x", 1)))
	root.size = size
	var models: PackedStringArray = _options.model.split(",")
	var states: PackedStringArray = _options.states.split(",")
	var columns := states.size() if _options.say == "" else _MOMENTS
	var sheet := Image.create(size.x * columns, size.y * models.size(), false, Image.FORMAT_RGB8)
	for row in models.size():
		var stage := _stage(models[row])
		var pictures: Array[Image] = []
		if _options.say == "":
			pictures = await _expressions(stage, states)
		else:
			pictures = await _speech(stage, _options.say)
		for column in pictures.size():
			pictures[column].convert(Image.FORMAT_RGB8)
			pictures[column].resize(size.x, size.y)
			sheet.blit_rect(
				pictures[column], Rect2i(Vector2i.ZERO, size), Vector2i(column, row) * size
			)
		stage.free()
	sheet.save_png(_options.out)
	quit()


func _expressions(stage: Node3D, states: PackedStringArray) -> Array[Image]:
	var pictures: Array[Image] = []
	var face: Node = stage.get_meta("face")
	var yawn: Yawn = stage.get_meta("yawn")
	var camera := root.get_camera_3d()
	for state in states:
		var amount := float(state.get_slice(":", 1)) if ":" in state else 1.0
		face.smile = amount if state.begins_with("smile") else 0.0
		face.worry = amount if state.begins_with("worry") else 0.0
		yawn.degrees = 8.0 * amount if state.begins_with("jaw") else 0.0
		var aside := Node3D.new()
		stage.add_child(aside)
		var way := {"left": 1.0, "right": -1.0}.get(state, 0.0) as float
		aside.global_position = face.eyes() + Vector3(2.0 * way, 0, 2.0)
		face.watch(aside if way != 0.0 else camera)
		face._blink = -1.0
		face._blink_in = 100.0
		pictures.append(await _picture(8))
	return pictures


func _speech(stage: Node3D, line: String) -> Array[Image]:
	var pictures: Array[Image] = []
	var face: Node = stage.get_meta("face")
	face.speaks_as.assign([&"anyone"])
	face.watch(root.get_camera_3d())
	face.smile = float(_options.smile)
	face._on_speech_started({"id": StringName(line), "speaker": "anyone"})
	var path := "%s/%s.ogg" % ["res://assets/audio/voice", line]
	var length := (load(path) as AudioStream).get_length()
	var step := maxi(1, roundi(length * 30.0 / _MOMENTS))
	for moment in _MOMENTS:
		pictures.append(await _picture(step))
	return pictures


func _picture(frames: int) -> Image:
	for frame in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _stage(model: String) -> Node3D:
	var stage := Node3D.new()
	root.add_child(stage)
	var body := _load(model)
	stage.add_child(body)
	if _options.rim == "0":
		for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			mesh.material_overlay = null
	var clips := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if clips != null and clips.has_animation(_options.clip):
		clips.play(_options.clip)
		clips.seek(0.5, true)
		clips.pause()
	var face: Node = load(_FACE).attach(body)
	var yawn := Yawn.new()
	face.get_parent().add_child(yawn)
	stage.set_meta("face", face)
	stage.set_meta("yawn", yawn)
	_light(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.fov = float(_options.fov)
	camera.near = 0.02
	var turn := deg_to_rad(float(_options.yaw))
	var aim: Vector3 = face.eyes() - Vector3(0, float(_options.down), 0.03)
	var away := Vector3(sin(turn), 0, cos(turn)) * float(_options.dist)
	camera.look_at_from_position(
		aim + away + Vector3(0, float(_options.down) + float(_options.height), 0), aim
	)
	camera.current = true
	return stage


func _load(model: String) -> Node3D:
	if not model.ends_with(".glb"):
		return (
			(load("res://assets/models/%s/%s.glb" % [model, model]) as PackedScene).instantiate()
			as Node3D
		)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	document.append_from_file(model, state)
	var body := document.generate_scene(state) as Node3D
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = load(_RIM) as Material
	return body


func _light(stage: Node3D) -> void:
	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0.30, 0.31, 0.33)
	air.tonemap_mode = Environment.TONE_MAPPER_AGX
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.72, 0.76, 0.84)
	air.ambient_light_energy = 0.6
	world.environment = air
	stage.add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 50, 0)
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = 1.3
	key.shadow_enabled = true
	stage.add_child(key)
	if _options.light == "sun":
		# Low, and straight behind.
		key.rotation_degrees = Vector3(-10, float(_options.yaw) + 160, 0)
		key.light_energy = 2.0
		air.ambient_light_energy = 0.25
	elif _options.light == "fire":
		key.light_color = Color(0.55, 0.68, 0.95)
		key.light_energy = 0.12
		air.background_color = Color(0.012, 0.014, 0.019)
		air.ambient_light_energy = 0.05
		var turn := deg_to_rad(float(_options.yaw))
		var ahead := -Vector3(sin(turn), 0, cos(turn))
		var fire := OmniLight3D.new()
		fire.position = ahead * 1.8 + ahead.cross(Vector3.UP) * 1.1 + Vector3(0, 0.5, 0)
		fire.light_color = Color(1.0, 0.42, 0.14)
		fire.light_energy = 6.0
		fire.omni_range = 12.0
		fire.shadow_enabled = true
		stage.add_child(fire)
