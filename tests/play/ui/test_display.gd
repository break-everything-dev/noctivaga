extends GutTest
## The display in play: it appears when asked, says the right thing and leaves again.

const INTERFACE := preload("res://src/ui/interface.tscn")

var _interface: Interface
var _camera: Camera3D


func before_each() -> void:
	Settings.persistent = false
	Settings.reset()
	TutorialPrompt.forget()
	_camera = Camera3D.new()
	add_child_autofree(_camera)
	_camera.make_current()
	_interface = INTERFACE.instantiate()
	add_child_autofree(_interface)
	Events.chapter_started.emit(&"circle")


func after_each() -> void:
	Speech.stop()
	Settings.reset()


func _let(seconds: float) -> void:
	await wait_physics_frames(ceili(seconds * 60.0))


func _press(action: StringName, seconds := 0.1) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await _let(seconds)


func _line(text: String, more := {}) -> Dictionary:
	var line := {
		"id": &"test", "text": text, "speaker": "naani", "channel": "spoken", "seconds": 2.0
	}
	line.merge(more, true)
	return line


func test_subtitles_come_and_go_with_the_voice() -> void:
	Events.speech_started.emit(_line("Mind the step."))
	await _let(0.2)
	assert_eq(_interface.subtitles.shown(), PackedStringArray(["Mind the step."]))
	Events.speech_finished.emit(&"test")
	await _let(0.3)
	assert_false(_interface.subtitles.visible)


func test_silent_lines_are_shown_even_without_subtitles() -> void:
	Settings.set_value(&"interface.subtitles", false)
	Events.speech_started.emit(_line("Hello?"))
	await _let(0.1)
	assert_true(_interface.subtitles.shown().is_empty())
	Events.speech_started.emit(_line("Hello?", {"silent": true}))
	await _let(0.1)
	assert_false(_interface.subtitles.shown().is_empty())


func test_a_long_line_turns_its_pages_in_time() -> void:
	var text := " ".join(PackedStringArray(range(60).map(func(n: int) -> String: return str(n))))
	Events.speech_started.emit(_line(text, {"seconds": 4.0}))
	await _let(0.2)
	var first := _interface.subtitles.shown()
	await _let(3.4)
	assert_ne(_interface.subtitles.shown(), first)


func test_a_hint_leaves_when_its_action_is_done() -> void:
	Events.hint_requested.emit(&"tutorial.crouch")
	await _let(0.5)
	var tutorial := _interface.hud.tutorial
	assert_eq(tutorial.hint_id(), &"tutorial.crouch")
	await _press(&"crouch")
	await _let(2.6)
	assert_eq(tutorial.hint_id(), &"")
	Events.hint_requested.emit(&"tutorial.crouch")
	assert_eq(tutorial.hint_id(), &"", "What was learned is not taught again")


func test_hints_can_be_turned_off() -> void:
	Settings.set_value(&"interface.hints", false)
	Events.hint_requested.emit(&"tutorial.crouch")
	assert_eq(_interface.hud.tutorial.hint_id(), &"")


func test_the_objective_is_shown_only_on_request() -> void:
	Events.objective_changed.emit(&"objective.go_down")
	await _let(0.3)
	assert_false(_interface.hud.objective.visible)
	Events.guide_pulsed.emit(Vector3.ZERO, Vector3.FORWARD)
	await _let(0.3)
	assert_true(_interface.hud.objective.visible)
	await _let(5.2)
	assert_false(_interface.hud.objective.visible)


func test_captions_name_the_direction() -> void:
	Settings.set_value(&"interface.captions", true)
	var captions: Captions = _interface.get_node("Words/Speech/Captions")
	Events.captioned.emit("A growl", Vector3(-20, 0, -2))
	Events.captioned.emit("A growl", Vector3(20, 0, -2))
	assert_eq(captions.texts(), PackedStringArray(["A growl, to the right"]), "Not said twice")
	Events.captioned.emit("Hounds baying", Vector3(0, 0, 30))
	Events.captioned.emit("Wind over ash", null)
	assert_eq(
		captions.texts(),
		PackedStringArray(["A growl, to the right", "Hounds baying, behind you", "Wind over ash"])
	)


func test_the_edge_shows_where_to_turn() -> void:
	var frame := Rect2(100, 100, 1000, 600)
	var right := ScreenCompass.locate(_camera, Vector3(50, 0, 0), frame)
	assert_false(right.is_in_view)
	assert_almost_eq(right.at.x, 1100.0, 40.0)
	var behind := ScreenCompass.locate(_camera, Vector3(0.1, 0, 50), frame)
	assert_almost_eq(behind.at.y, 700.0, 15.0)
	assert_almost_eq(behind.at.x, 600.0, 120.0)
	assert_gt(behind.outward.y, 0.9)


func test_each_kind_of_call_leaves_its_own_figure() -> void:
	var overlay: ListeningOverlay = _interface.hud.get_node("ListeningOverlay")
	var expected := {&"true": 4, &"hollow": 3, &"stumbling": 5, &"mute": 0}
	for kind: StringName in expected:
		var caller := AetherSource.new()
		caller.rhythm = load("res://data/tuning/word/%s.tres" % kind)
		add_child_autofree(caller)
		caller.send_call()
		await _let(2.0)
		var figure := overlay.figure_of(caller)
		assert_eq(figure.beats.size(), expected[kind], String(kind))
		assert_eq(figure.is_mute, kind == &"mute")


func test_the_word_is_marked_as_it_is_tapped() -> void:
	var word: WordRhythm = load("res://data/tuning/word/true.tres")
	Events.word_entry_started.emit(word)
	await _let(0.6)
	assert_true(_interface.hud.word_row.visible)
	Events.word_entry_tapped.emit(0, 0.0, true)
	await _let(0.9)
	Events.word_entry_tapped.emit(1, 0.0, true)
	assert_eq(_interface.hud.word_row.taps(), 2)
	Events.word_entry_finished.emit(false)
	Events.word_entry_started.emit(word)
	assert_eq(_interface.hud.word_row.taps(), 0)


func test_prompts_give_way_to_the_word() -> void:
	var gate := Interactable.new()
	gate.prompt_id = &"prompt.gate_door"
	add_child_autofree(gate)
	Events.interactable_focused.emit(gate)
	await _let(0.4)
	assert_true(_interface.hud.interact.visible)
	Events.listening_changed.emit(true)
	await _let(0.4)
	assert_false(_interface.hud.interact.visible)


func test_news_waits_until_the_scene_is_over() -> void:
	var notices := _interface.find_children("*", "Notices", true, false)[0] as Notices
	Events.cutscene_changed.emit(true)
	notices.add("A Record is added", "The Sound of Starlight")
	await _let(1.0)
	assert_false(notices.visible, "not now")
	Events.cutscene_changed.emit(false)
	await _let(1.0)
	assert_false(notices.visible, "nor in the next breath")
	await _let(2.5)
	assert_true(notices.visible)
	await _let(4.5)
	assert_false(notices.visible)


func test_the_beat_line_goes_when_nobody_beats_it() -> void:
	var row := _interface.find_children("*", "WordRow", true, false)[0] as WordRow
	Events.word_help_changed.emit(3)
	Events.word_entry_started.emit(preload("res://data/tuning/word/true.tres"))
	await _let(1.0)
	assert_true(row.visible)
	Events.word_entry_left.emit()
	await _let(1.5)
	assert_false(row.visible, "nothing is asked of him any more")
