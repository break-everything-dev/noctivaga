class_name Sequence
extends Node
## Directs a cutscene as plain awaited code. Get one from [method Chapter.sequence].
##
## [codeblock]
## var seq := sequence()
## await seq.shot($Shots/Gate, 4.0)
## await seq.say(&"ch1_040", $Master)
## seq.walk(player, $Marks/Threshold)  # not awaited: happens during the next line
## await seq.say(&"ch1_041")
## seq.finish()
## [/codeblock]
##
## Holding [i]skip[/i] makes every await return at once, so the rest of the script runs through
## and leaves everything where it would have ended. For that to hold, scripts change the world
## only through the sequence or in plain statements between the awaits.
##
## Actors are nodes with [code]walk_to(point, speed)[/code],
## [code]place_at(transform)[/code] and [code]play_animation(name)[/code]; anything else is moved
## and animated directly.

signal finished
signal _ticked

const _HOLD_TO_SKIP := 0.9
const _LOCK := &"sequence"
const _RETURN_TIME := 0.9

var skipped := false
## Seconds the scene has lasted, for whatever has to keep step with music. Many short waits add up
## to more than they say, because each ends with a frame.
var clock := 0.0

var _player: Player
var _camera := Camera3D.new()
var _shot_target: Node3D
var _shot_from: Transform3D
var _shot_from_fov := 0.0
var _shot_blend := 0.0
var _shot_time := 0.0
var _walking: Dictionary[Node3D, Node3D] = {}
var _held := 0.0
var _skippable := true
var _delta := 0.0


func _ready() -> void:
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.top_level = true
	_camera.attributes = Picture.attributes()
	_camera.far = 6000.0
	add_child(_camera)


## Takes the controls away and draws the bars.
func begin(player: Player, skippable: bool = true, bars: bool = true) -> void:
	_player = player
	_skippable = skippable
	if _player != null:
		_player.lock(_LOCK)
	if bars:
		Game.veil.letterbox(true)
	Events.cutscene_changed.emit(true)


func say(line_id: StringName, at: Variant = null) -> void:
	if not skipped:
		await Speech.say(line_id, at)


## Speaks a whole moment of the script, see [method Chapter.tell].
func tell(beat: StringName) -> void:
	if not skipped:
		await (get_parent() as Chapter).tell(beat)


func wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not skipped:
		await _ticked
		left -= _delta


## Shows the view from [param marker] for [param seconds]. The camera travels there over
## [param blend] seconds, or cuts if that is 0, and follows the marker if it moves.
func shot(marker: Node3D, seconds: float, blend: float = 0.0) -> void:
	var previous := get_viewport().get_camera_3d()
	if previous != null:
		_shot_from = previous.global_transform
		_shot_from_fov = previous.fov
	_shot_target = marker
	_shot_blend = blend if previous != null else 0.0
	_shot_time = 0.0
	_frame_shot(0.0)
	_camera.make_current()
	await wait(seconds)


## Walks an actor to a marker and turns it the way the marker faces.
func walk(actor: Node3D, marker: Node3D, speed: float = 1.6) -> void:
	_walking[actor] = marker
	if not skipped:
		_start_walk(actor, marker, speed)
	while _walking.has(actor) and not skipped:
		await _ticked
	_arrive(actor)


## Starts an animation and returns when it is over; a looping one returns at once.
func play(actor: Node3D, animation: StringName) -> void:
	var player := _animation_player_of(actor)
	if actor.has_method(&"play_animation"):
		actor.call(&"play_animation", animation)
	elif player != null and player.has_animation(animation):
		player.play(animation, 0.25)
	if player == null or not player.has_animation(animation):
		return
	var clip := player.get_animation(animation)
	if clip.loop_mode == Animation.LOOP_NONE:
		await wait(clip.length)


## Fades the picture out ([code]covered[/code]) or in.
func veil(covered: bool, seconds: float = 0.8, color: Color = Color.BLACK) -> void:
	var time := 0.0 if skipped else seconds
	if covered:
		Game.veil.cover(time, color)
	else:
		Game.veil.uncover(time)
	await wait(time)


## Ends the scene: actors arrive, the camera goes home, the controls return. Always call it.
## With [param stays_covered] the veil is left as it is, for a scene that ends in the dark or in the
## light because another place follows.
func finish(stays_covered: bool = false) -> void:
	for actor: Node3D in _walking.keys():
		_arrive(actor)
	if skipped and not stays_covered:
		await Game.veil.cover(0.0)
	Game.veil.letterbox(false, 0.0 if skipped else 0.6)
	if _player != null and _player.is_inside_tree():
		_player.camera.take_over(_camera if _camera.current and not skipped else null, _RETURN_TIME)
		_player.unlock(_LOCK)
	if skipped and not stays_covered:
		Game.veil.uncover(0.5)
	Events.cutscene_changed.emit(false)
	finished.emit()
	queue_free()


## Everything still to come happens at once.
func skip() -> void:
	if skipped or not _skippable:
		return
	skipped = true
	Speech.stop()
	Events.skip_progressed.emit(0.0)
	_ticked.emit()


func _process(delta: float) -> void:
	_delta = delta
	clock += delta
	_read_skip(delta)
	_frame_shot(delta)
	_ticked.emit()


func _read_skip(delta: float) -> void:
	if skipped or not _skippable:
		return
	var before := _held
	_held = _held + delta if Input.is_action_pressed(&"skip") else 0.0
	if _held != before:
		Events.skip_progressed.emit(clampf(_held / _HOLD_TO_SKIP, 0.0, 1.0))
	if _held >= _HOLD_TO_SKIP:
		skip()


func _frame_shot(delta: float) -> void:
	if _shot_target == null or not _shot_target.is_inside_tree():
		return
	_shot_time += delta
	var weight := 1.0
	if _shot_blend > 0.0:
		weight = smoothstep(0.0, 1.0, _shot_time / _shot_blend)
	var fov := (_shot_target as Camera3D).fov if _shot_target is Camera3D else _shot_from_fov
	_camera.fov = lerpf(_shot_from_fov, fov, weight)
	# A camera that has air of its own, as one that looks out from indoors, keeps it.
	_camera.environment = (
		(_shot_target as Camera3D).environment if _shot_target is Camera3D else null
	)
	_camera.global_transform = _shot_from.interpolate_with(
		_shot_target.get_global_transform_interpolated().orthonormalized(), weight
	)


func _start_walk(actor: Node3D, marker: Node3D, speed: float) -> void:
	if actor.has_method(&"walk_to"):
		@warning_ignore("redundant_await")
		await actor.call(&"walk_to", marker.global_position, speed)
	else:
		var seconds := actor.global_position.distance_to(marker.global_position) / speed
		var tween := actor.create_tween()
		tween.tween_property(actor, "global_position", marker.global_position, seconds)
		await tween.finished
	_walking.erase(actor)


func _arrive(actor: Node3D) -> void:
	if not _walking.has(actor):
		return
	var marker := _walking[actor]
	_walking.erase(actor)
	# A scene skipped in the last moment of a chapter may end after the chapter has been taken away.
	if not actor.is_inside_tree() or not marker.is_inside_tree():
		return
	if actor.has_method(&"place_at"):
		actor.call(&"place_at", marker.global_transform)
	else:
		actor.global_transform = marker.global_transform


func _animation_player_of(actor: Node3D) -> AnimationPlayer:
	var found := actor.find_children("*", "AnimationPlayer", true, false)
	return found[0] as AnimationPlayer if not found.is_empty() else null
