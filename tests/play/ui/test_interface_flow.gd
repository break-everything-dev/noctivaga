extends GutTest
## The interface around a real chapter: what opens when, and that play always gets its turn back.

const INTERFACE := preload("res://src/ui/interface.tscn")

var _interface: Interface


func before_each() -> void:
	Settings.persistent = false
	Settings.reset()
	Settings.set_value(&"interface.set_up", true)
	_interface = INTERFACE.instantiate()
	add_child_autofree(_interface)


func after_each() -> void:
	Game.set_paused(false)
	await Game.show_title()
	_interface.menus.close_all()
	Settings.reset()


func _press(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await wait_physics_frames(3)


## A real key, for whatever is not bound to a single action.
func _press_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await wait_physics_frames(3)


func test_the_title_gives_way_to_a_chapter() -> void:
	await Game.show_title()
	assert_true(_interface.menus.top() is TitleScreen)
	assert_false(_interface.hud.visible)
	await Game.goto_chapter(&"arena")
	assert_false(_interface.menus.is_open())
	assert_true(_interface.hud.visible)


func test_pausing_and_going_on_with_the_same_key() -> void:
	await Game.goto_chapter(&"arena")
	await _press_key(KEY_ESCAPE)
	assert_true(Game.is_paused())
	assert_true(_interface.menus.top() is PauseScreen)
	await _press_key(KEY_ESCAPE)
	assert_false(Game.is_paused())
	assert_false(_interface.menus.is_open())


func test_escape_in_the_options_goes_back_one_step_only() -> void:
	await Game.goto_chapter(&"arena")
	await _press_key(KEY_ESCAPE)
	_interface.menus.open(OptionsScreen.new())
	await _press_key(KEY_ESCAPE)
	assert_true(_interface.menus.top() is PauseScreen)
	assert_true(Game.is_paused())


func test_the_records_open_from_play_and_lead_back_to_it() -> void:
	await Game.goto_chapter(&"arena")
	await _press(&"records")
	assert_true(_interface.menus.top() is RecordsScreen)
	assert_true(Game.is_paused())
	await _press_key(KEY_ESCAPE)
	assert_false(Game.is_paused())
	assert_false(_interface.menus.is_open())


func test_losing_the_pad_pauses_the_journey() -> void:
	await Game.goto_chapter(&"arena")
	InputWatch.is_pad = true
	Input.joy_connection_changed.emit(0, false)
	assert_true(Game.is_paused())
	assert_true(_interface.menus.top() is PauseScreen)
	assert_false(InputWatch.is_pad)


func test_a_chapter_waits_for_its_card() -> void:
	var card := _interface.cards.chapter
	Events.chapter_loading.emit(&"house", &"")
	await wait_physics_frames(40)
	assert_true(card.visible)
	assert_eq(Game._curtain_holds, 1)
	await _press_key(KEY_SPACE)
	assert_eq(Game._curtain_holds, 0, "One press is enough")
	Events.chapter_started.emit(&"house")


func test_the_card_ends_by_itself() -> void:
	Events.chapter_loading.emit(&"house", &"")
	await wait_physics_frames(60 * 7)
	assert_eq(Game._curtain_holds, 0)
	Events.chapter_started.emit(&"house")


func test_a_retry_shows_no_card() -> void:
	Events.player_destroyed.emit(&"hound")
	Events.chapter_loading.emit(&"house", &"")
	assert_eq(Game._curtain_holds, 0)
	assert_true(_interface.cards.death.is_wanted)
	Events.chapter_started.emit(&"house")
	assert_false(_interface.cards.death.is_wanted)


func test_the_credits_follow_the_last_chapter() -> void:
	Events.chapter_finished.emit(Game.chapter_ids()[-1])
	await Game.show_title()
	assert_true(_interface.menus.top() is CreditsScreen)
	await _press_key(KEY_ESCAPE)
	assert_true(_interface.menus.top() is TitleScreen)


func test_the_first_start_asks_its_questions() -> void:
	Settings.set_value(&"interface.set_up", false)
	await Game.show_title()
	assert_true(_interface.menus.top() is FirstRunScreen)


func test_credits_are_read_from_the_file() -> void:
	var file := PackedStringArray(
		[
			"# Credits",
			"For us.",
			"## Fonts",
			"- **Name**, by [Someone](http://a.b/c), unchanged.",
			"",
			"Two",
			"lines.",
			"",
			"| Source | Path |",
			"|---|---|",
			"| Rock [a](b) | x/y |",
		]
	)
	var lines := CreditsText.read("\n".join(file))
	var texts := lines.map(func(line: CreditsText.Line) -> String: return line.text)
	assert_eq(texts, ["Fonts", "Name, by Someone, unchanged.", "Two lines.", "Rock a"])
	assert_eq(lines[0].kind, CreditsText.Kind.HEADING)
	assert_gt(CreditsText.read(FileAccess.get_file_as_string("res://CREDITS.md")).size(), 3)


func test_only_the_pad_in_use_stops_the_game() -> void:
	await Game.goto_chapter(&"arena")
	var watch := _interface.get_node("%InputWatch") as InputWatch
	InputWatch.is_pad = false
	watch._on_joy_connection_changed(0, false)
	assert_false(Game.is_paused(), "a pad that lies on the table may go")
	InputWatch.is_pad = true
	watch._on_joy_connection_changed(0, false)
	assert_true(Game.is_paused())
	assert_false(InputWatch.is_pad)


func test_an_earlier_chapter_asks_before_it_replaces_the_journey() -> void:
	SaveGame.wipe()
	SaveGame.write(&"first_fire", &"circle")
	var screen := ChaptersScreen.new()
	add_child_autofree(screen)
	watch_signals(screen)
	screen._walk(&"circle")
	assert_signal_emitted(screen, "screen_requested")
	assert_false(Game.is_changing())
	SaveGame.wipe()
