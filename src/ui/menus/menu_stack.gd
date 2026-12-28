class_name MenuStack
extends Control
## Holds the open menu screens, the ground behind them, and the one ember that shows what is
## chosen. Going back, focus that got lost, and the mouse pointer are settled here once for all.

## The last screen was closed and play may go on. Not sent by [method fade_out], after which
## something else takes the stage.
signal emptied

const _SHADE := 0.4
## Width of the plate beside the game, not counting the margin that wide screens add.
const _SIDE_PLATE := 700.0
const _TURN := 17.0
const _FOCUS_TURN := 1.6

var _screens: Array[MenuScreen] = []
var _shade := ColorRect.new()
var _plate := Plate.new()
var _stage := Control.new()
var _ember := Ember.new()
var _chosen: Control
var _is_leaving := false


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Look.chosen()
	_shade.color = Color(0, 0, 0, _SHADE)
	for part: Control in [_shade, _plate, _stage, _ember]:
		part.set_anchors_preset(PRESET_FULL_RECT)
		add_child(part)
	_stage.mouse_filter = MOUSE_FILTER_IGNORE
	# What lies behind a menu must not be clicked through it.
	_shade.mouse_filter = MOUSE_FILTER_STOP
	_plate.mouse_filter = MOUSE_FILTER_STOP
	resized.connect(_settle)
	_settle()


func _process(_delta: float) -> void:
	if _screens.is_empty():
		return
	_follow_focus()
	_show_pointer()


func _input(event: InputEvent) -> void:
	if _screens.is_empty() or not event.is_pressed() or event.is_echo():
		return
	if _is_leaving:
		get_viewport().set_input_as_handled()
		return
	if event.is_action(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()
	elif _is_moving(event) and get_viewport().gui_get_focus_owner() == null:
		get_viewport().set_input_as_handled()
		top().restore_focus()


func is_open() -> bool:
	return not _screens.is_empty()


func top() -> MenuScreen:
	return _screens.back() if not _screens.is_empty() else null


## Puts a screen on top.
func open(screen: MenuScreen) -> void:
	var below := top()
	if below != null:
		below.remember_focus()
		below.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
		below.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
		below.visible = screen.is_overlay
		below.is_active = false
	_screens.append(screen)
	_stage.add_child(screen)
	screen.screen_requested.connect(open)
	screen.closed.connect(_on_closed.bind(screen))
	_plate.turn_by(_TURN)
	_settle()
	_fade_in(screen)
	screen.restore_focus()
	_jump_ember()


## Closes everything and opens [param screen] alone.
func start_with(screen: MenuScreen) -> void:
	close_all()
	open(screen)


func close_all() -> void:
	var is_making_room := _is_leaving
	_is_leaving = false
	modulate.a = 1.0
	_stage.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	var was_open := is_open()
	for screen in _screens:
		screen.queue_free()
	_screens.clear()
	_chosen = null
	_settle()
	if was_open and not is_making_room:
		emptied.emit()


## Closes everything without haste, because something else is about to take the stage.
func fade_out(seconds := 0.5) -> void:
	if not is_open() or _is_leaving:
		return
	_is_leaving = true
	_stage.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, seconds)
	tween.tween_callback(_finish_leaving)


func _finish_leaving() -> void:
	# The next chapter may have been quicker.
	if _is_leaving:
		close_all()


func go_back() -> void:
	if top() != null:
		top().go_back()


func _on_closed(screen: MenuScreen) -> void:
	if screen != top():
		return
	Audio.sfx(&"ui_back")
	_screens.pop_back()
	screen.queue_free()
	_plate.turn_by(-_TURN)
	var below := top()
	if below == null:
		_chosen = null
		_settle()
		emptied.emit()
		return
	below.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	below.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
	below.is_active = true
	var was_hidden := not below.visible
	below.visible = true
	_settle()
	if was_hidden:
		_fade_in(below)
	below.returned()
	below.restore_focus()
	_jump_ember()


## Shows the ground that the topmost full screen asks for.
func _settle() -> void:
	visible = is_open()
	var ground := MenuScreen.Backdrop.NONE
	for screen in _screens:
		if not screen.is_overlay:
			ground = screen.backdrop
			_plate.set_engraving(screen.engraving)
	_shade.visible = ground == MenuScreen.Backdrop.GAME
	_plate.visible = ground != MenuScreen.Backdrop.NONE
	var is_side := ground == MenuScreen.Backdrop.GAME
	_plate.anchor_right = 0.0 if is_side else 1.0
	_plate.offset_right = _SIDE_PLATE + size.x * SafeFrame.SIDE if is_side else 0.0
	_ember.visible = is_open()


func _fade_in(screen: MenuScreen) -> void:
	screen.modulate.a = 0.0
	screen.create_tween().tween_property(screen, "modulate:a", 1.0, Look.CALM)


func _follow_focus() -> void:
	var owner_now := get_viewport().gui_get_focus_owner()
	if owner_now == null or not owner_now.has_method(&"ember_point"):
		_ember.visible = false
		_chosen = null
		return
	_ember.visible = true
	_ember.modulate.a = top().ember_strength
	var point := owner_now.call(&"ember_point") as Vector2 - _ember.global_position
	if owner_now != _chosen:
		if _chosen != null and is_instance_valid(_chosen):
			_plate.turn_by(
				signf(owner_now.global_position.y - _chosen.global_position.y) * _FOCUS_TURN
			)
			Audio.sfx(&"ui_move")
		_ember.send_to(point, _chosen == null)
		_chosen = owner_now
	elif _ember.is_at_rest():
		# The list scrolled or the window changed: the light belongs to the entry, not to the place.
		_ember.send_to(point, true)


## After a change of screen the light is simply there; it does not fly in from the last one.
func _jump_ember() -> void:
	_chosen = null


func _show_pointer() -> void:
	if DisplayServer.get_name() == "headless" or CommandLine.current().is_automated():
		return
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if InputWatch.is_pad else Input.MOUSE_MODE_VISIBLE


func _is_moving(event: InputEvent) -> bool:
	for action: StringName in [
		&"ui_up",
		&"ui_down",
		&"ui_left",
		&"ui_right",
		&"ui_accept",
		&"ui_focus_next",
		&"ui_focus_prev"
	]:
		if event.is_action(action):
			return true
	return false
