extends GutTest
## Listening, sending the Word, tapping it, and being answered.

const TRUE_WORD := preload("res://data/tuning/word/true.tres")

var _stage: TestStage


func before_each() -> void:
	_stage = TestStage.new()
	add_child_autofree(_stage)
	watch_signals(Events)
	await _stage.run(0.3)


func after_each() -> void:
	Settings.reset()


func _tap_beats(times: Array[float]) -> void:
	var before := 0.0
	for time in times:
		await _stage.run(time - before)
		_stage.hands.tap(&"call")
		before = time


func test_listening_slows_him_and_hushes_the_world() -> void:
	_stage.hands.hold(&"listen")
	_stage.hands.hold(&"move_forward")
	await _stage.run(1.2)
	assert_true(_stage.player.is_listening())
	assert_almost_eq(_stage.player.locomotion.speed(), 0.9, 0.05)
	assert_almost_eq(_stage.player.hearing.depth, 1.0, 0.01)
	assert_lt(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"World")), -10.0)
	_stage.hands.release(&"listen")
	await _stage.run(0.6)
	assert_signal_emit_count(Events, "listening_changed", 2)
	assert_almost_eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"World")), 0.0, 0.1)


func test_one_tap_sends_the_word_with_all_its_beats() -> void:
	_stage.hands.hold(&"listen")
	await _stage.run(0.5)
	_stage.hands.tap(&"call")
	await _stage.run(2.2)
	assert_signal_emit_count(Events, "aether_beat", 4)
	assert_signal_emit_count(Events, "word_sent", 1)


func test_breaking_off_sends_nothing() -> void:
	_stage.hands.hold(&"listen")
	await _stage.run(0.5)
	_stage.hands.tap(&"call")
	await _stage.run(0.6)
	_stage.hands.release(&"listen")
	await _stage.run(2.0)
	assert_signal_not_emitted(Events, "word_sent")


func test_a_true_voice_answers() -> void:
	var source := AetherSource.new()
	source.rhythm = TRUE_WORD
	source.answers = true
	source.answer_delay = 0.5
	source.position = Vector3(0, 1, -50)
	_stage.add_child(source)
	watch_signals(source)
	Events.word_sent.emit(Vector3.ZERO, true, _stage.player)
	await _stage.run(3.0)
	assert_signal_emit_count(source, "called", 1)
	assert_signal_emit_count(Events, "aether_beat", 4)


func test_the_player_can_beat_the_word_himself() -> void:
	var done := [false]
	var ask := func() -> void:
		await _stage.player.hearing.request_word()
		done[0] = true
	ask.call()
	await _stage.run(0.5)
	await _tap_beats([0.0, 0.9, 1.35, 1.8])
	await _stage.run(0.2)
	assert_true(done[0] as bool)
	assert_signal_emit_count(Events, "word_sent", 1)
	assert_false(_stage.player.is_locked())
	assert_signal_emit_count(Events, "word_entry_started", 1, "it is over with the last beat")


func test_a_wrong_figure_fails_and_may_be_tried_again() -> void:
	_stage.player.hearing.request_word()
	await _stage.run(0.5)
	await _tap_beats([0.0, 0.9, 1.8])
	await _stage.run(0.2)
	assert_signal_emitted_with_parameters(Events, "word_entry_finished", [false])
	assert_signal_not_emitted(Events, "word_sent")
	await _stage.run(1.0)
	await _tap_beats([0.0, 0.9, 1.35, 1.8])
	await _stage.run(0.2)
	assert_signal_emit_count(Events, "word_sent", 1)


func test_with_tapping_off_one_press_is_enough() -> void:
	Settings.set_value(&"game.tap_the_word", false)
	_stage.player.hearing.request_word()
	await _stage.run(0.5)
	_stage.hands.tap(&"call")
	await _stage.run(2.2)
	assert_signal_emit_count(Events, "word_sent", 1)


func test_he_goes_on_listening_until_the_word_is_beaten() -> void:
	_stage.player.hearing.request_word()
	await _stage.run(1.0)
	assert_true(_stage.player.is_listening())
	await _tap_beats([0.0, 0.9, 1.35, 1.8])
	await _stage.run(0.2)
	assert_false(_stage.player.is_listening())


func test_a_missed_beat_does_not_count_as_giving_up() -> void:
	var is_over := [false, false]
	var offer := func() -> void:
		is_over[1] = await _stage.player.hearing.offer_word(3.0, NightHearing.UNASKED)
		is_over[0] = true
	offer.call()
	await _stage.run(2.6)
	_stage.hands.tap(&"call")  # and no second beat, so the attempt fails
	await _stage.run(3.0)
	assert_signal_emitted_with_parameters(Events, "word_entry_finished", [false])
	assert_false(is_over[0], "he may try again")
	await _stage.run(4.0)
	assert_true(is_over[0], "now he has stopped")
	assert_false(is_over[1])
	assert_false(_stage.player.is_locked())
