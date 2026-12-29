class_name StillCapture
extends Node
## Renders the stills listed in a JSON file and quits. Started with [code]--shots=FILE
## --out=DIR[/code]; see tools/qa/shots.sh.
##
## One shot looks like this; everything but the chapter may be left out:
## [codeblock]
## {"name": "gate", "chapter": "circle", "checkpoint": "road",
##  "camera": {"position": [0, 3, 8], "look_at": [0, 1, 0], "fov": 60},
##  "place": [4, 0, -2], "face": 90,
##  "hold": ["move_forward"], "wait": 2.0, "action": "strike", "after": 0.2,
##  "frames": 6, "hide_player": false}
## [/codeblock]
## To judge a movement, add a strip:
## [codeblock]
## "play": [[0.0, "strike"], [0.3, "strike"], [0.9, "+move_forward"], [1.5, "-move_forward"]],
## "strip": {"count": 8, "every": 0.07, "side": [2.6, 1.2, 0]}
## [/codeblock]
## It takes that many pictures that many seconds apart, from a place relative to the player that
## travels with him, and joins them side by side. [code]play[/code] presses buttons meanwhile, at
## seconds after the wait: tapped, held (+) or let go (-).
##
## [code]camera[/code] may also be the name of any node in the chapter; without it the shot is
## taken by the game's own camera. Shots of the same chapter and checkpoint that follow each other
## share one loading, and nothing is drawn while time passes, so a long wait costs little.

const _DEFAULT_FRAMES := 6
const _DEFAULT_FOV := 60.0
const _STRIP_FRAMES := 2
const _STRIP_FOV := 48.0
const _STRIP_ASPECT := 0.8

var _shots: Array = []
var _folder := ""
var _loaded := ""
var _camera := Camera3D.new()
var _hands := AutopilotHands.new()


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_folder = CommandLine.current().out
	_shots = JsonFile.read_array(CommandLine.current().shots)
	if _shots.is_empty() or _folder.is_empty():
		printerr("--shots needs a JSON list of shots and --out a folder")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_folder)
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.attributes = Picture.attributes()
	_camera.far = 6000.0
	add_child(_camera)
	_run()


func _run() -> void:
	var failures := 0
	for index in _shots.size():
		var shot := _shots[index] as Dictionary
		var file := "%s/%s.png" % [_folder, shot.get("name", "shot_%02d" % index)]
		if await _take(shot, file):
			print("SHOT ", file.get_file())
		else:
			failures += 1
	get_tree().quit(1 if failures > 0 else 0)


func _take(shot: Dictionary, file: String) -> bool:
	RenderingServer.render_loop_enabled = false
	get_viewport().disable_3d = true  # see FilmCrew: what is drawn unseen costs as much
	if not await _load(shot):
		return false
	_arrange(shot)
	var held := PackedStringArray(shot.get("hold", []) as Array)
	for action in held:
		_hands.hold(action)
	await _pass_time(shot.get("wait", 0.5) as float)
	if shot.has("action"):
		_hands.tap(shot["action"] as String)
		await _pass_time(shot.get("after", 0.2) as float)
	_perform(shot.get("play", []) as Array)
	var picture := await _take_strip(shot) if shot.has("strip") else await _take_still(shot)
	_hands.let_go()
	return picture.save_png(file) == OK


## Runs beside the pictures. Its clock stands still while the scene does.
func _perform(steps: Array) -> void:
	var clock := 0.0
	for step: Array in steps:
		# Presses made while the scene stands still would be lost, so even the first one waits a tick.
		while clock <= (step[0] as float):
			await get_tree().physics_frame
			if not get_tree().paused:
				clock += 1.0 / Engine.physics_ticks_per_second
		var action := step[1] as String
		if action.begins_with("+"):
			_hands.hold(action.substr(1))
		elif action.begins_with("-"):
			_hands.release(action.substr(1))
		else:
			_hands.tap(action)


func _take_still(shot: Dictionary) -> Image:
	_aim(shot)
	return await _expose(shot.get("frames", _DEFAULT_FRAMES) as int)


func _take_strip(shot: Dictionary) -> Image:
	var strip := shot["strip"] as Dictionary
	var pictures: Array[Image] = []
	_camera.fov = strip.get("fov", _STRIP_FOV)
	_camera.make_current()
	for index in strip.get("count", 8) as int:
		var player := Game.chapter.player
		var side := _vector(strip.get("side", [2.6, 1.2, 0.0]))
		var middle := player.global_position + Vector3.UP * (strip.get("height", 1.0) as float)
		var place := player.global_position + side.rotated(Vector3.UP, player.rotation.y)
		_camera.look_at_from_position(place, middle)
		pictures.append(await _expose(_STRIP_FRAMES))
		await _pass_time(strip.get("every", 0.07) as float)
	return _join(pictures)


## Cuts the middle out of each picture, since he stands there, and puts them in a row.
func _join(pictures: Array[Image]) -> Image:
	var size := pictures[0].get_size()
	var width := mini(roundi(size.y * _STRIP_ASPECT), size.x)
	var row := Image.create(width * pictures.size(), size.y, false, pictures[0].get_format())
	for index in pictures.size():
		var middle := Rect2i((size.x - width) / 2, 0, width, size.y)
		row.blit_rect(pictures[index], middle, Vector2i(width * index, 0))
	return row


## Draws the scene as it stands. Fog and shadows need a few frames to settle; time does not pass
## meanwhile.
func _expose(frames: int) -> Image:
	RenderingServer.render_loop_enabled = true
	get_viewport().disable_3d = false
	get_tree().paused = true
	for frame in frames:
		await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	get_tree().paused = false
	RenderingServer.render_loop_enabled = false
	get_viewport().disable_3d = true
	return picture


func _load(shot: Dictionary) -> bool:
	var chapter := shot.get("chapter", "") as String
	var checkpoint := shot.get("checkpoint", "") as String
	var key := "%s/%s" % [chapter, checkpoint]
	if key == _loaded:
		return true
	await Game.goto_chapter(StringName(chapter), StringName(checkpoint))
	_loaded = key if Game.chapter != null else ""
	return Game.chapter != null


func _arrange(shot: Dictionary) -> void:
	var player := Game.chapter.player
	# A lock clears toggled buttons, so that one shot does not crouch because the last one did.
	player.lock(&"shot")
	player.unlock(&"shot")
	if shot.has("place"):
		var turn := deg_to_rad(shot.get("face", 0.0) as float)
		player.place_at(Transform3D(Basis(Vector3.UP, turn), _vector(shot["place"])))
	player.visible = not shot.get("hide_player", false)


func _aim(shot: Dictionary) -> void:
	var wanted: Variant = shot.get("camera")
	if wanted is Dictionary:
		var place := wanted as Dictionary
		_camera.fov = place.get("fov", _DEFAULT_FOV)
		_camera.look_at_from_position(_vector(place["position"]), _vector(place["look_at"]))
		_camera.make_current()
	elif wanted is String:
		var marker := Game.chapter.find_child(wanted as String, true, false) as Node3D
		if marker == null:
			printerr("No node called %s in this chapter" % wanted)
			return
		_camera.fov = (marker as Camera3D).fov if marker is Camera3D else _DEFAULT_FOV
		_camera.global_transform = marker.global_transform.orthonormalized()
		_camera.make_current()
	else:
		Game.chapter.player.camera.take_over(null)


func _pass_time(seconds: float) -> void:
	var left := roundi(seconds * Engine.physics_ticks_per_second)
	for tick in left:
		await get_tree().physics_frame


func _vector(numbers: Variant) -> Vector3:
	var list := numbers as Array
	return Vector3(list[0] as float, list[1] as float, list[2] as float)
