extends GutTest
## The two powers that never move: the Watcher that listens and the House that draws.

var _stage: CreatureStage


func before_each() -> void:
	_stage = CreatureStage.new()
	add_child_autofree(_stage)


func after_each() -> void:
	Audio.hush(0.0, 0.0)


func _ear(at: Vector3) -> WatcherEar:
	var ear := WatcherEar.new()
	ear.position = at
	_stage.add_child(ear)
	return ear


## Walks him to and fro below the ear and returns the stir at the end.
func _stir_after(ear: WatcherEar, seconds: float) -> float:
	var leg := [0]
	await _stage.run(
		seconds,
		func(time: float) -> void:
			if int(time / 4.0) != leg[0]:
				leg[0] = int(time / 4.0)
				var is_even := (leg[0] as int) % 2 == 0
				_stage.hands.hold(&"move_left" if is_even else &"move_right")
				_stage.hands.release(&"move_right" if is_even else &"move_left")
	)
	return ear.stir


func test_creeping_never_stirs_it() -> void:
	var ear := _ear(Vector3(0, 60, -40))
	_stage.hands.tap(&"crouch")
	_stage.hands.hold(&"move_left")
	assert_lt(await _stir_after(ear, 30.0), 0.15)


func test_jogging_makes_it_uneasy_and_running_wakes_it() -> void:
	var ear := _ear(Vector3(0, 60, -40))
	watch_signals(ear)
	_stage.hands.hold(&"move_left")
	await _stir_after(ear, 12.0)
	assert_signal_emitted(ear, "uneasy")
	assert_signal_not_emitted(ear, "woken")
	_stage.hands.hold(&"sprint")
	_stage.player.diskos.spin(true)
	await _stir_after(ear, 14.0)
	assert_signal_emitted(ear, "quivering")
	assert_signal_emitted(ear, "woken")


func test_it_forgets_slowly() -> void:
	var ear := _ear(Vector3(0, 60, -40))
	ear.stir = 0.5
	await _stage.run(10.0)
	assert_between(ear.stir, 0.25, 0.4)


func test_the_house_draws_him_more_the_longer_he_looks() -> void:
	var house := HousePull.new()
	house.position = Vector3(0, 0, -30)
	_stage.add_child(house)
	await _stage.run(0.5)
	var at_first := house.strength
	await _stage.run(7.0)
	assert_gt(house.strength, at_first * 1.5)
	assert_gt(_stage.player.pull.dread, 0.4)
	assert_lt(_stage.player.global_position.z, -0.5, "his feet move by themselves")
	Events.word_sent.emit(_stage.player.global_position, true, _stage.player)
	await _stage.run(0.3)
	assert_eq(house.strength, 0.0, "the Word breaks it")


func test_the_house_cannot_reach_far() -> void:
	var house := HousePull.new()
	house.position = Vector3(0, 0, -95)
	_stage.add_child(house)
	await _stage.run(1.0)
	assert_eq(house.strength, 0.0)
	assert_eq(_stage.player.pull.dread, 0.0)


func test_the_first_running_step_turns_the_ear() -> void:
	var ear := _ear(Vector3(0, 60, -40))
	watch_signals(ear)
	_stage.hands.hold(&"move_left")
	_stage.hands.hold(&"sprint")
	await _stage.run(1.5)
	assert_signal_emitted(ear, "uneasy")
	assert_lt(ear.attention.distance_to(_stage.player.global_position), 25.0)
