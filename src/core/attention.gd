class_name Attention
extends Node
## Notices when another window takes the focus, so that the game waits for the player. It also
## decides who owns the mouse, the camera or the menus. A lost gamepad is noticed by the interface,
## which knows whether one was in use.


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if CommandLine.current().is_automated() or DisplayServer.get_name() == "headless":
		return
	get_window().focus_exited.connect(on_focus_lost)
	get_window().focus_entered.connect(on_focus_gained)
	Events.pause_changed.connect(func(_paused: bool) -> void: _hand_over_mouse())
	Events.chapter_started.connect(func(_id: StringName) -> void: _hand_over_mouse())
	Events.title_entered.connect(_hand_over_mouse)


func on_focus_lost() -> void:
	Game.wait_for_player()


## Play that has already stopped stays so until the player says otherwise.
func on_focus_gained() -> void:
	Game.welcome_player()


func _hand_over_mouse() -> void:
	var is_playing := Game.chapter != null and not Game.is_paused()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if is_playing else Input.MOUSE_MODE_VISIBLE
