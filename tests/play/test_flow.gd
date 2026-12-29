extends GutTest
## The run of the game: chapters, checkpoints, retries, pausing and cutscenes, in the arena.


func before_all() -> void:
	SaveGame.wipe()


func after_each() -> void:
	Game.set_paused(false)
	await Game.show_title()


func after_all() -> void:
	SaveGame.wipe()


func _wait(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds * 60.0))


func test_a_chapter_starts_with_the_player_at_its_beginning() -> void:
	await Game.goto_chapter(&"arena")
	assert_not_null(Game.chapter)
	assert_almost_eq(Game.chapter.player.global_position.z, 8.0, 0.1)
	assert_false(Game.veil.is_covered())


func test_destroyed_returns_to_the_last_checkpoint_in_under_three_seconds() -> void:
	watch_signals(Events)
	await Game.goto_chapter(&"arena")
	Game.chapter.set_flag(&"door_open")
	Game.chapter.player.place_at(Transform3D(Basis.IDENTITY, Vector3(0, 0, -20)))
	await _wait(0.3)
	assert_signal_emitted_with_parameters(Events, "checkpoint_reached", [&"middle"])
	Game.chapter.player.place_at(Transform3D(Basis.IDENTITY, Vector3(9, 0, 5)))
	var first := Game.chapter
	Game.destroyed(&"test")
	Game.destroyed(&"test")
	await _wait(2.8)
	assert_ne(Game.chapter, first, "a fresh copy")
	assert_signal_emit_count(Events, "player_destroyed", 1)
	assert_almost_eq(Game.chapter.player.global_position.z, -20.0, 0.2)
	assert_true(Game.chapter.has_flag(&"door_open"), "what was done stays done")
	assert_false(Game.chapter.player.is_locked())


func test_an_unknown_chapter_leads_to_the_title() -> void:
	watch_signals(Events)
	await Game.goto_chapter(&"nowhere")
	assert_push_error("No such chapter: nowhere")
	await _wait(0.6)
	assert_signal_emitted(Events, "title_entered")
	assert_null(Game.chapter)


func test_pausing_stops_time_and_tells_everyone() -> void:
	await Game.goto_chapter(&"arena")
	watch_signals(Events)
	Game.set_paused(true)
	assert_true(get_tree().paused)
	Game.set_paused(false)
	assert_signal_emit_count(Events, "pause_changed", 2)


func test_a_scene_plays_in_order_and_gives_the_controls_back() -> void:
	await Game.goto_chapter(&"arena")
	var player := Game.chapter.player
	var mark := Marker3D.new()
	mark.position = Vector3(0, 0, 5)
	Game.chapter.add_child(mark)
	var seq := Game.chapter.sequence()
	assert_true(player.is_locked())
	await seq.walk(player, mark, 3.0)
	assert_almost_eq(player.global_position.z, 5.0, 0.3)
	await seq.shot(mark, 0.5)
	await seq.finish()
	assert_false(player.is_locked())
	assert_true(player.camera.camera.current)


func test_a_skipped_scene_ends_as_if_it_had_been_watched() -> void:
	await Game.goto_chapter(&"arena")
	var player := Game.chapter.player
	var mark := Marker3D.new()
	mark.position = Vector3(-4, 0, -2)
	Game.chapter.add_child(mark)
	var seq := Game.chapter.sequence()
	var steps: Array[String] = []
	var play := func() -> void:
		seq.walk(player, mark, 1.0)
		await seq.wait(30.0)
		steps.append("waited")
		await seq.shot(mark, 30.0)
		steps.append("shot")
		await seq.finish()
		steps.append("finished")
	play.call()
	await _wait(0.5)
	seq.skip()
	await _wait(0.2)
	assert_eq(steps, ["waited", "shot", "finished"] as Array[String])
	assert_almost_eq(player.global_position.x, -4.0, 0.1)
	assert_almost_eq(player.global_position.z, -2.0, 0.1)
	assert_false(player.is_locked())


func test_holding_skip_skips() -> void:
	await Game.goto_chapter(&"arena")
	var hands := AutopilotHands.new()
	var seq := Game.chapter.sequence()
	watch_signals(seq)
	hands.hold(&"skip")
	await _wait(0.5)
	assert_false(seq.skipped, "a touch is not enough")
	await _wait(0.6)
	assert_true(seq.skipped)
	hands.let_go()
	await seq.finish()


func test_speech_without_recordings_keeps_time() -> void:
	Speech.add_line(
		{"id": "test_1", "speaker": "wanderer", "text": "A line of about thirty letters."}
	)
	watch_signals(Events)
	Speech.say(&"test_1")
	await _wait(1.5)
	assert_true(Speech.is_speaking())
	await _wait(1.0)
	assert_false(Speech.is_speaking())
	assert_signal_emitted(Events, "speech_finished")


func test_an_encounter_can_be_skipped() -> void:
	await Game.goto_chapter(&"arena")
	assert_eq(Game.chapter.next_checkpoint(), &"middle")
	await Game.skip_encounter()
	assert_almost_eq(Game.chapter.player.global_position.z, -20.0, 0.2)
	assert_eq(Game.chapter.next_checkpoint(), &"")


func test_the_invulnerable_come_back_from_a_pit() -> void:
	Settings.set_value(&"game.invulnerable", true)
	await Game.goto_chapter(&"arena")
	await _wait(1.0)
	var player := Game.chapter.player
	watch_signals(Events)
	player.global_position = Vector3(0, -9, -20)
	await _wait(1.0)
	assert_signal_not_emitted(Events, "player_destroyed")
	assert_almost_eq(player.global_position.z, 8.0, 0.2)
	Settings.reset()


func test_a_fade_that_is_interrupted_lets_go_of_whoever_waits_for_it() -> void:
	var is_over := [false]
	var wait := func() -> void:
		await Game.veil.uncover(5.0)
		is_over[0] = true
	Game.veil.cover(0.0)
	wait.call()
	await wait_physics_frames(3)
	Game.veil.cover(0.0)
	await wait_physics_frames(3)
	assert_true(is_over[0])
	assert_true(Game.veil.is_covered())
	Game.veil.uncover(0.0)


func test_going_to_the_title_while_he_is_being_mourned_ends_there() -> void:
	watch_signals(Events)
	await Game.goto_chapter(&"arena")
	Game.destroyed(&"test")
	await _wait(0.4)
	await Game.show_title()
	await _wait(2.0)
	assert_null(Game.chapter, "the retry has been given up")
	assert_signal_emit_count(Events, "title_entered", 1)
	assert_false(Game.is_changing())
	await Game.goto_chapter(&"arena")
	assert_not_null(Game.chapter, "and a journey can be begun")


func test_nothing_else_begins_during_a_change() -> void:
	await Game.goto_chapter(&"arena")
	var first := Game.chapter
	watch_signals(Events)
	Game.destroyed(&"test")
	Game.set_paused(true)
	assert_false(Game.is_paused(), "there is no menu to choose from now")
	Game.skip_encounter()
	Game.finish_chapter()
	Game.start_new()
	assert_signal_not_emitted(Events, "chapter_finished")
	await _wait(2.8)
	assert_ne(Game.chapter, first)
	assert_eq(Game.chapter.chapter_id, &"arena")


func test_the_game_waits_for_a_player_who_left_during_a_change() -> void:
	var attention := Attention.new()
	add_child_autofree(attention)
	Game.goto_chapter(&"arena")
	attention.on_focus_lost()
	assert_false(Game.is_paused())
	await get_tree().create_timer(1.5).timeout  # runs on while paused
	assert_not_null(Game.chapter)
	assert_true(Game.is_paused(), "he is still away")
	Game.set_paused(false)
	Game.retry()
	attention.on_focus_lost()
	attention.on_focus_gained()
	await get_tree().create_timer(1.5).timeout  # runs on while paused
	assert_false(Game.is_paused(), "he was back in time")
	attention.on_focus_lost()
	assert_true(Game.is_paused(), "and in play it stops at once")


func test_an_overtaken_fade_releases_whoever_waited() -> void:
	var veil := ScreenVeil.new()
	add_child_autofree(veil)
	var released: Array[String] = []
	var wait_for := func(label: String, fade: Callable) -> void:
		await fade.call()
		released.append(label)
	wait_for.call("cover", veil.cover.bind(5.0))
	wait_for.call("uncover", veil.uncover.bind(0.1))
	assert_eq(released, ["cover"] as Array[String])
	await wait_seconds(0.3)
	assert_eq(released, ["cover", "uncover"] as Array[String])


func test_a_new_journey_is_saved_as_soon_as_it_begins() -> void:
	SaveGame.wipe()
	await Game.start_new()
	assert_true(SaveGame.has_progress(), "whoever leaves in the first minute may continue")
	assert_eq(SaveGame.read()["chapter"], String(Game.chapter_ids()[0]))


func test_a_journey_saved_elsewhere_still_goes_on() -> void:
	SaveGame.write(&"no_such_fire", &"arena", {"door_open": true})
	await Game.goto_chapter(&"arena", &"no_such_fire")
	assert_almost_eq(Game.chapter.player.global_position.z, 8.0, 0.1, "at the beginning")
	assert_false(Game.chapter.has_flag(&"door_open"))
	SaveGame.write(&"x", &"prologue")
	SaveGame.write(&"x", &"no_such_chapter")
	await Game.resume()
	assert_eq(Game.chapter.chapter_id, &"prologue", "the farthest one that is known")
	assert_eq(SaveGame.read()["chapter"], "no_such_chapter", "nothing was forgotten")
	SaveGame.wipe()
