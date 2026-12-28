extends GutTest
## Beats, conditions, Records and abilities: what chapters are built from.


func before_all() -> void:
	SaveGame.wipe()


func after_all() -> void:
	SaveGame.wipe()
	await Game.show_title()


func before_each() -> void:
	await Game.goto_chapter(&"arena")


func test_a_beat_is_told_in_order_and_by_condition() -> void:
	var chapter := Game.chapter
	chapter.chapter_id = &"house"
	var beats := {}
	for line: Dictionary in JsonFile.read_array("res://data/script/house.json"):
		if line.has("beat"):
			beats.get_or_add(line["beat"], []).append(line)
	assert_gt(beats.size(), 0)
	var beat := StringName((beats.keys() as Array)[0] as String)
	var heard: Array[StringName] = []
	var note := func(line: Dictionary) -> void:
		heard.append(line["id"] as StringName)
		Speech.stop.call_deferred()
	Events.speech_started.connect(note)
	watch_signals(Events)
	await chapter.tell(beat)
	Events.speech_started.disconnect(note)
	assert_eq(heard.size(), 1, "stopping the speech ends the beat")
	assert_eq(heard[0], StringName(beats[String(beat)][0]["id"] as String))
	assert_signal_emitted_with_parameters(Events, "beat_finished", [&"house", beat])


func test_conditions_come_from_the_chapter_or_the_journey() -> void:
	var chapter := Game.chapter
	assert_false(chapter.holds(&"youth_saved"))
	assert_true(chapter.holds(&"not_caught_by_ear"))
	SaveGame.remember(&"youth_saved", true)
	assert_true(chapter.holds(&"youth_saved"))
	chapter.set_flag(&"ear_half")
	assert_true(chapter.holds(&"ear_half"))


func test_records_unlock_themselves() -> void:
	watch_signals(Events)
	Events.beat_started.emit(&"circle", &"first_fire")
	assert_signal_emitted_with_parameters(Events, "record_unlocked", [&"rec_fire_hole"])
	Events.beat_started.emit(&"circle", &"hounds")
	assert_false(SaveGame.has_record(&"rec_hound"), "it has to be survived")
	Events.beat_finished.emit(&"circle", &"hounds")
	assert_true(SaveGame.has_record(&"rec_hound"))
	Events.thing_found.emit(&"slate")
	assert_true(SaveGame.has_record(&"rec_called_to_a_star"))


func test_abilities_can_be_taken_and_given() -> void:
	var player := Game.chapter.player
	var hands := AutopilotHands.new()
	player.allow(&"sprint", false)
	player.arm(false)
	hands.hold(&"move_forward")
	hands.hold(&"sprint")
	hands.tap(&"spin")
	await wait_physics_frames(60)
	assert_almost_eq(player.locomotion.speed(), 4.2, 0.1, "in the meadow he cannot run")
	assert_false(player.diskos.spinning)
	assert_false(player.diskos.visible)
	player.allow(&"sprint", true)
	await wait_physics_frames(60)
	assert_almost_eq(player.locomotion.speed(), 6.0, 0.1)
	hands.let_go()


func test_an_exchange_is_spoken_once() -> void:
	assert_true(Speech.bark(&"talk_bread"))
	Speech.stop()
	assert_false(Speech.bark(&"talk_bread"))


func test_barks_do_not_repeat_themselves() -> void:
	var heard: Array[StringName] = []
	var note := func(line: Dictionary) -> void: heard.append(line["id"] as StringName)
	Events.speech_started.connect(note)
	for round in 3:
		Speech.bark(&"idle_dunes")
		Speech.stop()
		await wait_physics_frames(60 * 8)
	Events.speech_started.disconnect(note)
	assert_eq(heard.size(), 3)
	assert_ne(heard[0], heard[1])
	assert_ne(heard[1], heard[2])
