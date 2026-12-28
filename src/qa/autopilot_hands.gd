class_name AutopilotHands
extends RefCounted
## Presses buttons for the autopilot. It goes through the same input events as a person's hands,
## so whatever it proves is proved for players too.

var _held: Dictionary[StringName, float] = {}


## Keeps an action pressed. Calling it again only changes the strength.
func hold(action: StringName, strength: float = 1.0) -> void:
	if is_equal_approx(_held.get(action, 0.0), strength):
		return
	_held[action] = strength
	_send(action, true, strength)


func release(action: StringName) -> void:
	if _held.has(action):
		_held.erase(action)
		_send(action, false, 0.0)


## Presses and lets go a moment later.
func tap(action: StringName) -> void:
	_send(action, true, 1.0)
	var tree := Engine.get_main_loop() as SceneTree
	await tree.physics_frame
	await tree.physics_frame
	_send(action, false, 0.0)


func let_go() -> void:
	for action: StringName in _held.keys():
		release(action)


## Leans a pair of opposite actions like a stick.
func lean(negative: StringName, positive: StringName, amount: float) -> void:
	if absf(amount) < 0.01:
		release(negative)
		release(positive)
	elif amount < 0.0:
		release(positive)
		hold(negative, -amount)
	else:
		release(negative)
		hold(positive, amount)


func _send(action: StringName, pressed: bool, strength: float) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = strength
	Input.parse_input_event(event)
