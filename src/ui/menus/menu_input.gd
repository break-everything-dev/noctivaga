class_name MenuInput
extends RefCounted
## Gives the engine's menu actions the buttons they lack: the engine binds none on a pad for
## accepting and going back, and none on the left hand's side of the keyboard.

const _PAD: Dictionary[StringName, JoyButton] = {
	&"ui_accept": JOY_BUTTON_A,
	&"ui_cancel": JOY_BUTTON_B,
	&"menu_previous": JOY_BUTTON_LEFT_SHOULDER,
	&"menu_next": JOY_BUTTON_RIGHT_SHOULDER,
	&"menu_extra": JOY_BUTTON_X,
}
const _KEYS: Dictionary[StringName, Key] = {
	&"ui_up": KEY_W,
	&"ui_down": KEY_S,
	&"ui_left": KEY_A,
	&"ui_right": KEY_D,
	&"menu_previous": KEY_Q,
	&"menu_next": KEY_E,
	&"menu_extra": KEY_R,
}


## Safe to call more than once.
static func install() -> void:
	for action in _PAD:
		var event := InputEventJoypadButton.new()
		event.button_index = _PAD[action]
		_bind(action, event)
	for action in _KEYS:
		var event := InputEventKey.new()
		event.physical_keycode = _KEYS[action]
		_bind(action, event)


static func _bind(action: StringName, event: InputEvent) -> void:
	event.device = -1
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
