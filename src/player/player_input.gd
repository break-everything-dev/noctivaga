class_name PlayerInput
extends Node
## Turns devices into intentions: where to go, what is held, what was just asked for.
##
## It remembers presses for a moment ([method take]), so an action asked for slightly too early
## still happens, and it hides the difference between holding and toggling a button.

## Actions that are held or toggled, with the setting that decides which.
const _HELD: Dictionary[StringName, StringName] = {
	&"walk": &"controls.walk_mode",
	&"sprint": &"controls.sprint_mode",
	&"crouch": &"controls.crouch_mode",
	&"spin": &"controls.spin_mode",
	&"listen": &"controls.listen_mode",
	&"hand": &"controls.hand_mode",
	&"frame": &"controls.frame_mode",
}
const _PRESSED: Array[StringName] = [
	&"dodge", &"strike", &"call", &"throw", &"interact", &"guide", &"sprint"
]
## Stick or key input below this counts as none.
const _DEAD := 0.12

## Seconds a press is remembered. Set from [PlayerTuning].
var buffer_time := 0.2
var is_pad := false

var _forbidden: Dictionary[StringName, bool] = {}
var _latched: Dictionary[StringName, bool] = {}
var _pressed_at: Dictionary[StringName, float] = {}
var _clock := 0.0
var _mouse_motion := Vector2.ZERO
var _is_blocked := false
var _may_look := true


func _physics_process(delta: float) -> void:
	_clock += delta


func _unhandled_input(event: InputEvent) -> void:
	_note_device(event)
	if event is InputEventMouseMotion:
		_mouse_motion += (event as InputEventMouseMotion).screen_relative
		return
	if _is_blocked:
		return
	for action in _PRESSED:
		if event.is_action_pressed(action) and not _forbidden.has(action):
			_pressed_at[action] = _clock
	for action: StringName in _HELD:
		if event.is_action_pressed(action):
			_latched[action] = not _latched.get(action, false)


## Blocks everything, or everything but looking around.
func set_blocked(blocked: bool, may_look: bool = false) -> void:
	_is_blocked = blocked
	_may_look = not blocked or may_look
	if blocked:
		_pressed_at.clear()
		_latched.clear()


## Forbidden actions are ignored however they are pressed, until they are allowed again.
func set_allowed(action: StringName, allowed: bool) -> void:
	if allowed:
		_forbidden.erase(action)
	else:
		_forbidden[action] = true


## Where he should go, relative to the camera: x right, y back, length up to 1.
func move() -> Vector2:
	if _is_blocked:
		return Vector2.ZERO
	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back", _DEAD)


## Movement of the look stick or keys, -1 to 1 on each axis.
func look_stick() -> Vector2:
	if not _may_look:
		return Vector2.ZERO
	return Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", _DEAD)


## Mouse movement in pixels since the last call.
func take_mouse_motion() -> Vector2:
	var motion := _mouse_motion
	_mouse_motion = Vector2.ZERO
	return motion if _may_look else Vector2.ZERO


## True while an action is wanted, whether the player holds the button or toggled it.
func wants(action: StringName) -> bool:
	if _is_blocked or _forbidden.has(action):
		return false
	return _latched.get(action, false) if is_toggled(action) else Input.is_action_pressed(action)


## True while the button is physically down, whatever the hold or toggle setting says.
func is_held(action: StringName) -> bool:
	return not (_is_blocked or _forbidden.has(action)) and Input.is_action_pressed(action)


## Whether one press turns this action on and another turns it off.
func is_toggled(action: StringName) -> bool:
	var mode := Settings.get_value(_HELD[action]) as String
	# Clicking a stick and holding it down while steering hurts, so on a pad sprint latches.
	return mode == "toggle" or (mode == "auto" and is_pad)


## Ends a toggled action from the game's side, for example a sprint that came to a stop.
func release(action: StringName) -> void:
	_latched[action] = false


## True once for each recent press. Taking it uses it up.
func take(action: StringName) -> bool:
	if not has_recent(action):
		return false
	_pressed_at.erase(action)
	return true


func has_recent(action: StringName) -> bool:
	return _clock - _pressed_at.get(action, -INF) <= buffer_time


func _note_device(event: InputEvent) -> void:
	var from_pad := event is InputEventJoypadButton
	if event is InputEventJoypadMotion:
		from_pad = absf((event as InputEventJoypadMotion).axis_value) > 0.4
	var from_desk := event is InputEventKey or event is InputEventMouseButton
	if (from_pad and not is_pad) or (from_desk and is_pad):
		is_pad = from_pad
		_latched.clear()
		Events.input_device_changed.emit(is_pad)
