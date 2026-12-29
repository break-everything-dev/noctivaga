extends GutTest
## Silent Ones: what they notice, that one can always walk away, and that time enough is given.

const SILENT := "res://src/creatures/silent_one/silent_one.tscn"

var _stage: CreatureStage


func before_each() -> void:
	seed(3)
	_stage = CreatureStage.new()
	add_child_autofree(_stage)


func after_each() -> void:
	Audio.hush(0.0, 0.0)


func _silent(at: Vector3, degrees: float = 180.0) -> SilentOne:
	return _stage.put(SILENT, at, degrees) as SilentOne


func test_a_man_who_walks_in_the_dark_is_nothing_to_it() -> void:
	var silent := _silent(Vector3(0, 0, -14))
	_stage.hands.hold(&"move_right", 0.5)
	await _stage.run(6.0)
	assert_eq(silent.senses.state, Senses.Awareness.UNAWARE)


func test_light_brings_it_from_afar() -> void:
	var silent := _silent(Vector3(0, 0, -34))
	_stage.player.diskos.spin(true)
	var noticed := await _stage.time_until(
		func() -> bool: return silent.states.is_in(&"Regard"), 6.0
	)
	assert_between(noticed, 0.0, 4.0)
	var comes := await _stage.time_until(
		func() -> bool: return silent.states.is_in(&"Approach"), 6.0
	)
	assert_between(comes, 2.0, 5.0, "after a long look")
	await _stage.run(4.0)
	assert_lt(silent.mover.speed(), _stage.player.tuning.jog_speed, "and never faster than a jog")


func test_the_word_turns_it_within_forty_metres() -> void:
	var near := _silent(Vector3(0, 0, -25))
	var far := _silent(Vector3(0, 0, -50))
	await _stage.run(0.3)
	Events.word_sent.emit(_stage.player.global_position, true, _stage.player)
	await _stage.run(0.5)
	assert_true(near.states.is_in(&"Regard"))
	assert_false(far.states.is_in(&"Regard"))


func test_whoever_walks_away_is_never_caught() -> void:
	var silent := _silent(Vector3(0, 0, -6))
	silent.senses.alert(_stage.player.global_position, 1.0)
	await _stage.run(1.0)
	# Backwards towards +Z at a walk.
	_stage.hands.hold(&"move_back", 0.6)
	watch_signals(silent)
	await _stage.run(25.0)
	assert_signal_not_emitted(silent, "closed_on")
	assert_gt(silent.distance_to(_stage.player.global_position), 5.0)


func test_reaching_out_takes_long_and_can_be_escaped() -> void:
	var silent := _silent(Vector3(0, 0, -3.5))
	silent.senses.alert(_stage.player.global_position, 1.0)
	_stage.player.diskos.spin(true)
	await _stage.time_until(func() -> bool: return silent.states.is_in(&"Grasp"), 12.0)
	assert_eq(_stage.tells.size(), 1)
	assert_gt((_stage.tells[0]["lands_at"] as float) - _stage.clock, 1.7)
	await _stage.run(0.4)
	# At a walk: whoever runs from it now is followed.
	_stage.hands.hold(&"move_back", 0.6)
	await _stage.run(1.4)
	assert_false(silent.states.is_in(&"Grasp"))


func test_it_takes_the_sound_away() -> void:
	var bus := AudioServer.get_bus_index(&"World")
	var silent := _silent(Vector3(0, 0, -5))
	await _stage.run(1.5)
	assert_lt(AudioServer.get_bus_volume_db(bus), -12.0)
	assert_gt(_stage.player.pull.dread, 0.5)
	silent.free()
	await _stage.run(1.2)
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), 0.0, 0.5, "and gives it back")


## Runs away from it, to the side, from this far in front of its back.
func _run_past(metres: float) -> SilentOne:
	var silent := _silent(Vector3(0, 0, -metres), 0.0)
	_stage.hands.hold(&"move_right")
	_stage.hands.hold(&"sprint")
	return silent


func test_whoever_runs_within_thirty_metres_is_noticed_at_once() -> void:
	var near := _run_past(25.0)
	var far := _silent(Vector3(0, 0, 45), 0.0)
	var noticed := await _stage.time_until(func() -> bool: return near.is_hunting(), 3.0)
	assert_between(noticed, 0.0, 0.6, "in the dark and behind its back")
	assert_eq(far.senses.state, Senses.Awareness.UNAWARE)


func test_nobody_outruns_it() -> void:
	var silent := _run_past(12.0)
	watch_signals(silent)
	await _stage.time_until(func() -> bool: return silent.states.is_in(&"Approach"), 4.0)
	await _stage.run(2.0)
	assert_gt(silent.mover.speed(), _stage.player.tuning.sprint_speed)
	assert_gt(_stage.player.pull.dread, 0.6, "and he feels it")
	var is_taken := func() -> bool: return get_signal_emit_count(silent, "closed_on") > 0
	await _stage.time_until(is_taken, 25.0)
	assert_eq(_stage.tells.size(), 1, "announced all the same")
	assert_signal_emitted_with_parameters(silent, "closed_on", [_stage.player])
	assert_lt(silent.distance_to(_stage.player.global_position), 3.0, "from beside him")


func test_stopping_to_run_saves_him_even_then() -> void:
	var silent := _run_past(20.0)
	watch_signals(silent)
	await _stage.time_until(func() -> bool: return silent.states.is_in(&"Approach"), 4.0)
	await _stage.run(1.5)
	_stage.hands.release(&"sprint")
	_stage.hands.hold(&"walk")
	await _stage.run(25.0)
	assert_signal_not_emitted(silent, "closed_on")
	assert_false(silent.is_hunting())


func test_the_difficulty_decides_how_far_running_is_felt() -> void:
	Settings.set_value(&"game.difficulty", "wanderer")
	var silent := _run_past(25.0)
	await _stage.run(1.0)
	assert_eq(silent.senses.state, Senses.Awareness.UNAWARE)
	Settings.reset()
