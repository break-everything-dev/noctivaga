extends GutTest
## Every menu can be used with the keyboard alone, the pad alone and the mouse alone, and there is
## always a way back.

const INTERFACE := preload("res://src/ui/interface.tscn")
const PAD_BUTTONS: Dictionary[Key, JoyButton] = {
	KEY_UP: JOY_BUTTON_DPAD_UP,
	KEY_DOWN: JOY_BUTTON_DPAD_DOWN,
	KEY_LEFT: JOY_BUTTON_DPAD_LEFT,
	KEY_RIGHT: JOY_BUTTON_DPAD_RIGHT,
	KEY_ENTER: JOY_BUTTON_A,
	KEY_ESCAPE: JOY_BUTTON_B,
	KEY_E: JOY_BUTTON_RIGHT_SHOULDER,
}

var _interface: Interface
var _stack: MenuStack
var _has_pad := false


func before_each() -> void:
	Settings.persistent = false
	Settings.reset()
	SaveGame.wipe()
	_has_pad = false
	_interface = INTERFACE.instantiate()
	add_child_autofree(_interface)
	_stack = _interface.menus


func after_each() -> void:
	_stack.close_all()
	Settings.reset()
	SaveGame.wipe()
	InputWatch.is_pad = false


# --- Hands ---


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		Input.parse_input_event(_event(key, pressed))
		await wait_physics_frames(2)


func _event(key: Key, pressed: bool) -> InputEvent:
	if _has_pad and PAD_BUTTONS.has(key):
		var button := InputEventJoypadButton.new()
		button.button_index = PAD_BUTTONS[key]
		button.pressed = pressed
		return button
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	return event


func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.position = at
		button.global_position = at
		button.pressed = pressed
		get_viewport().push_input(button, true)
		await wait_physics_frames(2)


func _chosen() -> Control:
	return get_viewport().gui_get_focus_owner()


func _open(screen: MenuScreen) -> void:
	_stack.open(screen)
	await wait_physics_frames(3)


func _title() -> TitleScreen:
	return Interface.TITLE.instantiate()


func _screens() -> Array[Callable]:
	return [
		_title,
		func() -> MenuScreen: return PauseScreen.new("Go down"),
		func() -> MenuScreen: return OptionsScreen.new(),
		func() -> MenuScreen: return OptionsScreen.new("bindings"),
		func() -> MenuScreen: return RecordsScreen.new(),
		func() -> MenuScreen: return ChaptersScreen.new(),
		func() -> MenuScreen: return DifficultyScreen.new(func() -> void: pass),
		func() -> MenuScreen: return FirstRunScreen.new(func() -> void: pass),
		func() -> MenuScreen: return ConfirmBand.new("Title", "Text", func() -> void: pass),
	]


func _focusable(root: Node) -> Array[Control]:
	var found: Array[Control] = []
	for child in root.get_children():
		var control := child as Control
		if (
			control != null
			and control.focus_mode == Control.FOCUS_ALL
			and control.is_visible_in_tree()
		):
			found.append(control)
		found.append_array(_focusable(child))
	return found


## Everything that can be reached from [param start] with the four directions.
func _reachable(start: Control) -> Dictionary[Control, bool]:
	var seen: Dictionary[Control, bool] = {start: true}
	var open: Array[Control] = [start]
	while not open.is_empty():
		var control: Control = open.pop_back()
		for side: Side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
			# Left and right change the value of a row and never leave it.
			if (control is OptionRow or control is TabStrip) and side in [SIDE_LEFT, SIDE_RIGHT]:
				continue
			var next := control.find_valid_focus_neighbor(side)
			if next != null and not seen.has(next):
				seen[next] = true
				open.append(next)
	return seen


# --- Tests ---


func test_no_choice_is_a_dead_end() -> void:
	SaveGame.write(&"", Game.chapter_ids()[3])
	for build in _screens():
		var screen: MenuScreen = build.call()
		var screen_name := (screen.get_script() as GDScript).get_global_name()
		await _open(screen)
		var all := _focusable(screen)
		assert_gt(all.size(), 1, screen_name)
		for control in all:
			var reachable := _reachable(control)
			assert_eq(reachable.size(), all.size(), "%s from %s" % [screen_name, control])
		_stack.close_all()
		await wait_physics_frames(2)


func test_something_is_always_chosen_and_shown() -> void:
	for build in _screens():
		await _open(build.call() as MenuScreen)
		assert_not_null(_chosen())
		assert_true(_chosen().has_method(&"ember_point"))
		_stack.close_all()
		await wait_physics_frames(2)


func test_a_lost_choice_comes_back_with_the_first_press() -> void:
	await _open(PauseScreen.new(""))
	_chosen().release_focus()
	await _press(KEY_DOWN)
	assert_not_null(_chosen())


func test_every_setting_can_be_reached_with_keys_and_with_the_pad() -> void:
	for pad: bool in [false, true]:
		_has_pad = pad
		var visited: Dictionary[StringName, bool] = {}
		await _open(OptionsScreen.new())
		for page in 7:
			var first := _chosen()
			for step in 60:
				if _chosen() is OptionRow:
					visited[(_chosen() as OptionRow).key] = true
				await _press(KEY_DOWN)
				if _chosen() == first:
					break
			await _press(KEY_E)
		for spec in Settings.describe():
			if spec["category"] != "internal":
				assert_true(visited.has(spec["key"]), "%s, pad: %s" % [spec["key"], pad])
		_stack.close_all()
		await wait_physics_frames(2)


func test_every_kind_of_setting_changes_with_left_and_right() -> void:
	for pad: bool in [false, true]:
		_has_pad = pad
		await _open(OptionsScreen.new("interface"))
		assert_eq((_chosen() as OptionRow).key, &"interface.theme")
		await _press(KEY_RIGHT)
		assert_eq(Settings.get_value(&"interface.theme"), "vellum")
		await _press(KEY_LEFT)
		assert_eq(Settings.get_value(&"interface.theme"), "night")
		await _press(KEY_DOWN)
		await _press(KEY_DOWN)
		await _press(KEY_ENTER)
		assert_false(Settings.get_value(&"interface.subtitles") as bool)
		await _press(KEY_DOWN)
		await _press(KEY_RIGHT)
		assert_almost_eq(Settings.get_value(&"interface.subtitle_size") as float, 1.1, 0.001)
		_stack.close_all()
		Settings.reset()
		await wait_physics_frames(2)


func test_going_back_leads_step_by_step_to_the_title_and_stops_there() -> void:
	for pad: bool in [false, true]:
		_has_pad = pad
		var title := _title()
		await _open(title)
		for build: Callable in _screens().slice(1, 7):
			var screen: MenuScreen = build.call()
			await _open(screen)
			assert_eq(_stack.top(), screen)
			await _press(KEY_ESCAPE)
			assert_eq(_stack.top(), title)
			assert_not_null(_chosen())
		await _press(KEY_ESCAPE)
		assert_eq(_stack.top(), title, "The title stays")
		_stack.close_all()
		await wait_physics_frames(2)


func test_the_choice_is_remembered_when_a_screen_closes() -> void:
	await _open(PauseScreen.new(""))
	await _press(KEY_DOWN)
	await _press(KEY_DOWN)
	var before := _chosen()
	await _press(KEY_ENTER)
	assert_true(_stack.top() is OptionsScreen)
	await _press(KEY_ESCAPE)
	assert_eq(_chosen(), before)


func test_a_new_button_replaces_the_old_one_on_its_own_side() -> void:
	await _open(OptionsScreen.new("bindings"))
	BindingRow.is_pad_column = false
	while (_chosen() as OptionRow).key != &"bind.call":
		await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	assert_true(_stack.top() is BindingCapture)
	await _press(KEY_K)
	assert_eq(Settings.get_value(&"bind.call"), "pad:north, key:K")
	assert_true(_stack.top() is OptionsScreen)


func test_a_button_in_use_is_only_taken_after_asking() -> void:
	await _open(OptionsScreen.new("bindings"))
	BindingRow.is_pad_column = false
	while (_chosen() as OptionRow).key != &"bind.call":
		await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	await _press(KEY_G)
	assert_true(_stack.top() is ConfirmBand)
	await _press(KEY_ENTER)
	assert_eq(Settings.get_value(&"bind.call"), "key:F, pad:north", "No is the first answer")
	await _press(KEY_ENTER)
	await _press(KEY_G)
	await _press(KEY_RIGHT)
	await _press(KEY_ENTER)
	assert_eq(Settings.get_value(&"bind.call"), "pad:north, key:G")
	assert_eq(Settings.get_value(&"bind.throw"), "pad:left_shoulder")


func test_waiting_for_a_button_can_be_cancelled() -> void:
	await _open(OptionsScreen.new("bindings"))
	var before: String = Settings.get_value(&"bind.move_forward")
	await _press(KEY_ENTER)
	await _press(KEY_ESCAPE)
	assert_true(_stack.top() is OptionsScreen)
	await _press(KEY_ENTER)
	await wait_physics_frames(60 * 9)
	assert_true(_stack.top() is OptionsScreen, "It gives up by itself")
	assert_eq(Settings.get_value(&"bind.move_forward"), before)


func test_buttons_that_are_never_wanted_together_may_be_shared() -> void:
	var event := InputBindings.event_from_text("key:E")
	assert_eq(BindingBook.conflict(&"hand", event), &"")
	assert_eq(BindingBook.conflict(&"call", event), &"interact")
	assert_eq(BindingBook.conflict(&"skip", event), &"")


func test_the_mouse_alone_is_enough() -> void:
	await _open(_title())
	# The way into the options.
	for item in _focusable(_stack.top()):
		if (item as MenuItem).text_id == &"menu.options":
			await _click(item.get_global_rect().get_center())
			break
	assert_true(_stack.top() is OptionsScreen)
	var tabs := _stack.top().find_children("*", "TabStrip", true, false)[0] as TabStrip
	await _click(tabs.global_position + tabs._boxes[6].get_center())
	var rows: Array[Control] = _focusable(_stack.top()).filter(
		func(control: Control) -> bool: return control is ToggleRow
	)
	var row := rows[0] as ToggleRow
	assert_eq(row.key, &"interface.subtitles")
	var box := row.value_box()
	await _click(row.global_position + box.position + Vector2(box.size.x * 0.25, 30.0))
	assert_false(Settings.get_value(&"interface.subtitles") as bool)
	for hint: HintButton in _stack.top().find_children("*", "HintButton", true, false):
		if hint.action == &"ui_cancel":
			await _click(hint.get_global_rect().get_center())
			break
	assert_true(_stack.top() is TitleScreen)


func test_the_first_questions_lead_to_the_title() -> void:
	var is_done := [false]
	await _open(FirstRunScreen.new(func() -> void: is_done[0] = true))
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	await _press(KEY_UP)
	await _press(KEY_ENTER)
	await _press(KEY_ENTER)
	await _press(KEY_UP)
	await _press(KEY_ENTER)
	assert_true(is_done[0])
	assert_eq(Game.difficulty, &"wanderer")
	assert_true(Settings.get_value(&"interface.set_up") as bool)


func test_long_languages_and_large_text_stay_on_the_screen() -> void:
	var window := get_window()
	var old_size := window.size
	window.size = Vector2i(1280, 720)
	Settings.set_value(&"interface.scale", 1.5)
	var long := _long_translation()
	TranslationServer.add_translation(long)
	TranslationServer.set_locale("de")
	SaveGame.write(&"", Game.chapter_ids()[7])
	for build in _screens():
		var screen: MenuScreen = build.call()
		var screen_name := (screen.get_script() as GDScript).get_global_name()
		await _open(screen)
		await wait_physics_frames(3)
		var room := Rect2(Vector2.ZERO, screen.get_viewport_rect().size).grow(1.0)
		for control in _words(screen):
			var box := control.get_global_rect()
			assert_true(room.encloses(box), "%s: %s %s in %s" % [screen_name, control, box, room])
		_stack.close_all()
		await wait_physics_frames(2)
	TranslationServer.set_locale("en")
	TranslationServer.remove_translation(long)
	window.size = old_size


## Labels and entries that do not scroll.
func _words(root: Node) -> Array[Control]:
	var found: Array[Control] = []
	for child in root.get_children():
		if child is ScrollContainer or (child is Control and not (child as Control).visible):
			continue
		if child is Label and not (child as Label).text.is_empty():
			found.append(child as Control)
		elif child is BaseButton or child is TabStrip or child is PromptText:
			found.append(child as Control)
		found.append_array(_words(child))
	return found


func _long_translation() -> Translation:
	var long := Translation.new()
	long.locale = "de"
	for path in JsonFile.list(TextCatalogue.FOLDER):
		var texts := JsonFile.read_dictionary(path)
		for id: String in texts:
			var text := texts[id] as String
			long.add_message(
				id, text + " " + text.left(ceili(text.length() * 0.4)).replace("{", "")
			)
	return long
