class_name GreatSpyGlass
extends Node3D
## The Great Spy-Glass: a slow, heavy eye that can be turned on anything in the Land.
##
## The player sweeps it with look or move. Near something worth seeing it grows reluctant to move
## on, sharpens, and draws closer; that is how one knows. Things may be found in any order. A ring
## of marks round the picture stands for the horizon: dark for what has not been found yet, bright
## for what has.

## The eye has rested on something new.
signal found(id: StringName)
## The player looks away for good.
signal closed

## Degrees from the middle within which a thing pulls at the Glass, and at which it counts.
const _REACH := 5.0
const _CATCH := 2.7
const _REST := 0.55
const _WIDE := 21.0
const _CLOSE := 8.5
## Degrees per second for a full stick, and per pixel of the mouse, at the wide view.
const _TURN := 34.0
const _PER_PIXEL := 0.042
## Share of the speed left with something in the middle.
const _RELUCTANCE := 0.4
const _LIFT := Vector2(-30.0, 9.0)
const _WEIGHT := 6.5
## Seconds without a find after which the Glass drifts by itself to the nearest thing not yet seen,
## and how fast, in degrees per second.
const _PATIENCE := 12.0
const _DRIFT := 9.0

@export var eye: Camera3D
@export var picture: ColorRect
## What can be found, as landmarks below the vista. Their order does not matter.
@export var targets: Array[Landmark] = []
## The instrument in the Tower, which turns with the eye.
@export var yoke_path: NodePath
@export var tube_path: NodePath

var is_open := false
var may_close := false

var _heading := Vector2(0.0, -9.0)
var _speed := Vector2.ZERO
var _mouse := Vector2.ZERO
var _seen: Dictionary[StringName, bool] = {}
var _rested := 0.0
var _focus := 0.0
var _resting_on: Landmark
var _whirr: AudioStreamPlayer3D
var _since_find := 0.0

@onready var _yoke := get_node_or_null(yoke_path) as Node3D
@onready var _tube := get_node_or_null(tube_path) as Node3D


func _ready() -> void:
	picture.visible = false
	set_process(false)


func open(air: Environment) -> void:
	is_open = true
	eye.environment = air
	picture.visible = true
	set_process(true)
	_whirr = Audio.loop(&"spyglass_move", self)
	_turn(0.0)
	eye.make_current()


func close() -> void:
	if not is_open:
		return
	is_open = false
	picture.visible = false
	set_process(false)
	if _whirr != null:
		_whirr.queue_free()
	closed.emit()


func found_count() -> int:
	return _seen.size()


func has_found(id: StringName) -> bool:
	return _seen.has(id)


## For whoever skips the Glass, and for a retry behind it.
func count_as_found(id: StringName) -> void:
	_seen[id] = true


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		_mouse += (event as InputEventMouseMotion).screen_relative
	elif may_close and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	var near := _nearest()
	var offness := _offness(near) if near != null else 180.0
	_since_find += delta
	_steer(near, offness, delta)
	_rest_on(near if offness < _CATCH else null, delta)
	var wanted := 1.0 if _resting_on != null else smoothstep(_REACH, _CATCH, offness) * 0.35
	_focus = lerpf(_focus, wanted, 1.0 - exp(-delta * 2.2))
	eye.fov = lerpf(_WIDE, _CLOSE, _focus)
	_draw_picture()


func _steer(near: Landmark, offness: float, delta: float) -> void:
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", 0.12)
	stick += Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", 0.12)
	var pad := Settings.get_value(&"controls.pad_sensitivity") as float
	var hand := Settings.get_value(&"controls.mouse_sensitivity") as float
	var wish := stick.limit_length(1.0) * _TURN * pad
	wish += _mouse * _PER_PIXEL * hand / maxf(delta, 0.001)
	_mouse = Vector2.ZERO
	var is_pushed := wish.length() > 0.5
	var pace := eye.fov / _WIDE
	if near != null:
		pace *= lerpf(_RELUCTANCE, 1.0, smoothstep(0.0, _REACH, offness))
	# It is three metres of brass: it starts slowly, and it does not stop at once.
	_speed = _speed.lerp(wish * pace, 1.0 - exp(-delta * _WEIGHT))
	if near != null and not is_pushed and offness < _REACH:
		_speed += _pull_of(near) * delta * 5.0
	var next := _nearest_unseen()
	if next != null and _since_find > _PATIENCE and _resting_on == null:
		_heading_drift(next, delta)
	_turn(delta)
	if _whirr != null:
		_whirr.volume_db = linear_to_db(clampf(_speed.length() / 20.0, 0.001, 1.0)) - 12.0


## It has been used by many watchmen, and knows by itself where there is something to see.
func _heading_drift(target: Landmark, delta: float) -> void:
	var way := _pull_of(target)
	var step := way.limit_length(_DRIFT * delta)
	_heading += Vector2(step.x, -step.y)


func _nearest_unseen() -> Landmark:
	var best: Landmark = null
	for target in targets:
		if not _seen.has(target.id) and (best == null or _offness(target) < _offness(best)):
			best = target
	return best


func _turn(delta: float) -> void:
	_heading.x = wrapf(_heading.x + _speed.x * delta, -180.0, 180.0)
	_heading.y = clampf(_heading.y - _speed.y * delta, _LIFT.x, _LIFT.y)
	eye.rotation_degrees = Vector3(_heading.y, -_heading.x, 0.0)
	if _yoke != null:
		_yoke.rotation_degrees.y = -_heading.x
	if _tube != null:
		_tube.rotation_degrees.x = _heading.y


func _rest_on(target: Landmark, delta: float) -> void:
	if target == null:
		_rested = 0.0
		_resting_on = null
		return
	_rested += delta
	if _rested < _REST or _resting_on == target:
		return
	_resting_on = target
	Audio.sfx(&"spyglass_focus", self)
	if not _seen.has(target.id):
		_seen[target.id] = true
		_since_find = 0.0
		Audio.sfx(&"spyglass_found")
		Events.landmark_seen.emit(target.id)
		found.emit(target.id)


## Degrees still to go to the middle of a target, as the heading counts them.
func _pull_of(target: Landmark) -> Vector2:
	var place := _place_of(target)
	return Vector2(wrapf(place.x - _heading.x, -180.0, 180.0), _heading.y - place.y)


func _place_of(target: Landmark) -> Vector2:
	var offset := target.global_position - eye.global_position
	var flat := Vector2(offset.x, offset.z).length()
	return Vector2(rad_to_deg(atan2(offset.x, -offset.z)), rad_to_deg(atan2(offset.y, flat)))


func _offness(target: Landmark) -> float:
	return _pull_of(target).length()


func _nearest() -> Landmark:
	var best: Landmark = null
	for target in targets:
		if best == null or _offness(target) < _offness(best):
			best = target
	return best


func _draw_picture() -> void:
	var marks := PackedVector2Array()
	for target in targets:
		marks.append(Vector2(deg_to_rad(_place_of(target).x), 1.0 if _seen.has(target.id) else 0.0))
	var material := picture.material as ShaderMaterial
	material.set_shader_parameter(&"heading", deg_to_rad(_heading.x))
	var next := _nearest_unseen()
	var way := _pull_of(next) if next != null else Vector2.ZERO
	var is_outside := smoothstep(eye.fov * 0.4, eye.fov * 0.55, way.length())
	material.set_shader_parameter(&"waiting", way.normalized() * is_outside)
	material.set_shader_parameter(&"focus", _focus)
	material.set_shader_parameter(&"marks", marks)
	material.set_shader_parameter(&"mark_count", marks.size())
	material.set_shader_parameter(&"aspect", picture.size.x / maxf(picture.size.y, 1.0))
