class_name Attention
extends Node
## Notices when the player is no longer there: another window has the focus, or the gamepad has
## gone. The game waits. It also decides who owns the mouse, the camera or the menus.


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if CommandLine.current().is_automated() or DisplayServer.get_name() == "headless":
		return
	get_window().focus_exited.connect(_wait_for_player)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	Events.pause_changed.connect(func(_paused: bool) -> void: _hand_over_mouse())
	Events.chapter_started.connect(func(_id: StringName) -> void: _hand_over_mouse())
	Events.title_entered.connect(_hand_over_mouse)


func _wait_for_player() -> void:
	if Game.chapter != null:
		Game.set_paused(true)


func _hand_over_mouse() -> void:
	var is_playing := Game.chapter != null and not Game.is_paused()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if is_playing else Input.MOUSE_MODE_VISIBLE


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if not connected:
		_wait_for_player()
