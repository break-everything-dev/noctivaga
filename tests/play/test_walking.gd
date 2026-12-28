extends GutTest
## Measures how the Wanderer walks, runs, turns and stops, through real input.

var _stage: TestStage


func before_each() -> void:
	_stage = TestStage.new()
	add_child_autofree(_stage)
	await _stage.run(0.3)


func _speed() -> float:
	return _stage.player.locomotion.speed()


func test_reaches_jogging_speed_quickly() -> void:
	_stage.hands.hold(&"move_forward")
	var time := await _stage.time_until(func() -> bool: return _speed() >= 4.15)
	assert_between(time, 0.08, 0.22, "about 0.15 s, plus a tick of input")


func test_every_gait_has_its_speed() -> void:
	_stage.hands.hold(&"move_forward")
	_stage.hands.hold(&"walk")
	await _stage.run(1.0)
	assert_almost_eq(_speed(), 2.2, 0.05, "walk")
	_stage.hands.release(&"walk")
	await _stage.run(0.6)
	assert_almost_eq(_speed(), 4.2, 0.05, "jog")
	_stage.hands.hold(&"sprint")
	await _stage.run(1.0)
	assert_almost_eq(_speed(), 6.0, 0.05, "sprint")
	_stage.hands.release(&"sprint")
	_stage.hands.tap(&"crouch")
	await _stage.run(1.0)
	assert_almost_eq(_speed(), 1.4, 0.05, "crouch")


func test_the_stick_covers_every_pace() -> void:
	var last := 0.0
	for push: float in [0.3, 0.5, 0.7, 0.85, 1.0]:
		_stage.hands.hold(&"move_forward", push)
		await _stage.run(0.6)
		assert_gt(_speed(), last + 0.3, "faster at %.2f" % push)
		last = _speed()


func test_running_gets_him_up() -> void:
	_stage.hands.tap(&"crouch")
	_stage.hands.hold(&"move_forward")
	await _stage.run(0.5)
	assert_eq(_stage.player.stance, Player.Stance.CROUCH)
	_stage.hands.hold(&"sprint")
	await _stage.run(0.8)
	assert_almost_eq(_speed(), 6.0, 0.05)


func test_stopping_distance_can_be_learned() -> void:
	_stage.hands.hold(&"move_forward")
	await _stage.run(1.0)
	var at := _stage.player.global_position
	_stage.hands.release(&"move_forward")
	await _stage.run(0.6)
	var slid := at.distance_to(_stage.player.global_position)
	assert_eq(_speed(), 0.0)
	assert_between(slid, 0.25, 0.6, "a jog stops within a step")


func test_turning_back_at_a_run_costs_time_but_never_sticks() -> void:
	_stage.hands.hold(&"move_forward")
	_stage.hands.hold(&"sprint")
	await _stage.run(1.2)
	_stage.hands.release(&"move_forward")
	_stage.hands.hold(&"move_back")
	var player := _stage.player
	var back := func() -> bool: return player.locomotion.flat_velocity.z > 4.0
	var time := await _stage.time_until(back)
	assert_between(time, 0.25, 0.75)


func test_the_body_never_turns_past_where_it_goes() -> void:
	_stage.hands.hold(&"move_right")
	var furthest := [0.0]
	var player := _stage.player
	var watch := func(_t: float) -> void:
		furthest[0] = minf(furthest[0] as float, rad_to_deg(player.rotation.y))
	await _stage.run(1.0, watch)
	assert_almost_eq(furthest[0] as float, -90.0, 1.0, "a critically damped turn has no overshoot")


func test_walks_up_stairs_without_stopping() -> void:
	for step in 6:
		var height := 0.3 * (step + 1)
		_stage.add_child(
			TestStage.block(Vector3(4, height, 0.5), Vector3(0, height * 0.5, -3.0 - 0.5 * step))
		)
	_stage.add_child(TestStage.block(Vector3(4, 1.8, 20), Vector3(0, 0.9, -16.0)))
	_stage.hands.hold(&"move_forward")
	var slowest := [INF]
	var player := _stage.player
	var watch := func(t: float) -> void:
		if t > 0.4:
			slowest[0] = minf(slowest[0] as float, player.locomotion.speed())
	await _stage.run(2.2, watch)
	assert_almost_eq(player.global_position.y, 1.8, 0.05)
	assert_gt(slowest[0] as float, 2.5, "steps must not catch the feet")


func test_a_wall_is_not_a_step() -> void:
	_stage.add_child(TestStage.block(Vector3(4, 0.6, 2), Vector3(0, 0.3, -3.0)))
	_stage.hands.hold(&"move_forward")
	await _stage.run(1.5)
	assert_almost_eq(_stage.player.global_position.y, 0.0, 0.02)


func test_a_buffered_dodge_still_happens() -> void:
	_stage.hands.tap(&"dodge")
	await _stage.run(0.40)
	_stage.hands.tap(&"dodge")
	await _stage.run(0.2)
	var player := _stage.player
	assert_true(player.states.is_in(&"Dodge"), "asked for a little early, done all the same")
	assert_almost_eq(player.stamina.current, player.tuning.stamina - 40.0, 1.0)


func test_a_dodge_covers_its_distance_and_is_safe_at_first() -> void:
	var player := _stage.player
	var at := player.global_position
	var safe := [0.0]
	_stage.hands.tap(&"dodge")
	await _stage.time_until(func() -> bool: return player.states.is_in(&"Dodge"))
	var watch := func(_t: float) -> void:
		if player.vigour.hurtbox.is_safe():
			safe[0] = (safe[0] as float) + TestStage.TICK
	await _stage.run(player.tuning.dodge_time, watch)
	assert_almost_eq(at.distance_to(player.global_position), 3.6, 0.25)
	assert_almost_eq(safe[0] as float, 0.25, 0.04)


func test_sprinting_ends_when_the_breath_does() -> void:
	_stage.hands.hold(&"move_forward")
	_stage.hands.hold(&"sprint")
	var player := _stage.player
	var time := await _stage.time_until(func() -> bool: return player.stamina.is_winded, 15.0)
	assert_between(time, 5.0, 10.0)
	await _stage.run(0.5)
	assert_almost_eq(_speed(), 4.2, 0.1, "he falls back to a jog")


func test_locks_are_counted() -> void:
	var player := _stage.player
	player.lock(&"a")
	player.lock(&"a")
	player.lock(&"b")
	_stage.hands.hold(&"move_forward")
	player.unlock(&"a")
	player.unlock(&"b")
	await _stage.run(0.3)
	assert_eq(_speed(), 0.0, "one reason is left")
	player.unlock(&"a")
	await _stage.run(0.3)
	assert_gt(_speed(), 3.0)


func test_walks_to_a_point_by_himself() -> void:
	var player := _stage.player
	await player.walk_to(Vector3(3, 0, -4), 2.0)
	await _stage.run(0.1)
	assert_almost_eq(player.global_position.x, 3.0, 0.3)
	assert_almost_eq(player.global_position.z, -4.0, 0.3)
