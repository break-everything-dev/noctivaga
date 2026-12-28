class_name InputBindings
extends RefCounted
## Turns input events into short readable text and back, for example
## [code]"key:W, axis:left_y-"[/code].
##
## Text keeps bindings editable in the settings file and settable from the command line.
## Keys are physical positions, so WASD stays a cross on every keyboard layout.

const _MOUSE: Dictionary[String, MouseButton] = {
	"left": MOUSE_BUTTON_LEFT,
	"right": MOUSE_BUTTON_RIGHT,
	"middle": MOUSE_BUTTON_MIDDLE,
	"wheel_up": MOUSE_BUTTON_WHEEL_UP,
	"wheel_down": MOUSE_BUTTON_WHEEL_DOWN,
	"back": MOUSE_BUTTON_XBUTTON1,
	"forward": MOUSE_BUTTON_XBUTTON2,
}
const _PAD: Dictionary[String, JoyButton] = {
	"south": JOY_BUTTON_A,
	"east": JOY_BUTTON_B,
	"west": JOY_BUTTON_X,
	"north": JOY_BUTTON_Y,
	"back": JOY_BUTTON_BACK,
	"start": JOY_BUTTON_START,
	"left_stick": JOY_BUTTON_LEFT_STICK,
	"right_stick": JOY_BUTTON_RIGHT_STICK,
	"left_shoulder": JOY_BUTTON_LEFT_SHOULDER,
	"right_shoulder": JOY_BUTTON_RIGHT_SHOULDER,
	"up": JOY_BUTTON_DPAD_UP,
	"down": JOY_BUTTON_DPAD_DOWN,
	"left": JOY_BUTTON_DPAD_LEFT,
	"right": JOY_BUTTON_DPAD_RIGHT,
}
const _AXIS: Dictionary[String, JoyAxis] = {
	"left_x": JOY_AXIS_LEFT_X,
	"left_y": JOY_AXIS_LEFT_Y,
	"right_x": JOY_AXIS_RIGHT_X,
	"right_y": JOY_AXIS_RIGHT_Y,
	"left_trigger": JOY_AXIS_TRIGGER_LEFT,
	"right_trigger": JOY_AXIS_TRIGGER_RIGHT,
}
## Accept events from every keyboard, mouse and pad.
const _ANY_DEVICE := -1


static func to_text(events: Array[InputEvent]) -> String:
	var parts := PackedStringArray()
	for event in events:
		var part := event_to_text(event)
		if not part.is_empty():
			parts.append(part)
	return ", ".join(parts)


## Returns the events in [param text]; parts that make no sense are left out.
static func from_text(text: String) -> Array[InputEvent]:
	var events: Array[InputEvent] = []
	for part in text.split(",", false):
		var event := event_from_text(part.strip_edges())
		if event != null:
			events.append(event)
	return events


static func event_to_text(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return "key:" + OS.get_keycode_string(code)
	if event is InputEventMouseButton:
		return _named("mouse:", _MOUSE.find_key((event as InputEventMouseButton).button_index))
	if event is InputEventJoypadButton:
		return _named("pad:", _PAD.find_key((event as InputEventJoypadButton).button_index))
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		var direction := "-" if motion.axis_value < 0.0 else "+"
		var axis_text := _named("axis:", _AXIS.find_key(motion.axis))
		return axis_text + direction if not axis_text.is_empty() else ""
	return ""


static func event_from_text(text: String) -> InputEvent:
	var device := text.get_slice(":", 0)
	var control := text.trim_prefix(device + ":")
	var event: InputEvent = null
	if device == "key":
		event = _key_event(control)
	elif device == "mouse" and _MOUSE.has(control):
		event = InputEventMouseButton.new()
		(event as InputEventMouseButton).button_index = _MOUSE[control]
	elif device == "pad" and _PAD.has(control):
		event = InputEventJoypadButton.new()
		(event as InputEventJoypadButton).button_index = _PAD[control]
	elif device == "axis" and _AXIS.has(control.left(-1)):
		event = InputEventJoypadMotion.new()
		(event as InputEventJoypadMotion).axis = _AXIS[control.left(-1)]
		(event as InputEventJoypadMotion).axis_value = -1.0 if control.ends_with("-") else 1.0
	if event != null:
		event.device = _ANY_DEVICE
	return event


## Replaces everything bound to [param action].
static func apply(action: StringName, text: String) -> void:
	InputMap.action_erase_events(action)
	for event in from_text(text):
		InputMap.action_add_event(action, event)


static func _key_event(key_name: String) -> InputEvent:
	var code := OS.find_keycode_from_string(key_name)
	if code == KEY_NONE:
		return null
	var event := InputEventKey.new()
	event.physical_keycode = code
	return event


static func _named(prefix: String, control: Variant) -> String:
	return prefix + String(control) if control != null else ""
