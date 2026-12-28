extends GutTest
## Stones, hands, burdens, the pull of the House, harm, and things to use.

var _stage: TestStage


func before_each() -> void:
	_stage = TestStage.new()
	add_child_autofree(_stage)
	watch_signals(Events)
	await _stage.run(0.3)


func _companion_at(at: Vector3) -> Node3D:
	var companion := Node3D.new()
	companion.add_to_group(Bond.COMPANION_GROUP)
	companion.position = at
	_stage.add_child(companion)
	return companion


func test_a_thrown_stone_clatters_where_it_lands() -> void:
	_stage.hands.hold(&"throw")
	await _stage.run(0.4)
	assert_true(_stage.player.stones.is_aiming())
	_stage.hands.release(&"throw")
	await _stage.run(2.5)
	assert_signal_emitted(Events, "stone_landed")
	var landing := get_signal_parameters(Events, "stone_landed", 0)[0] as Vector3
	assert_between(-landing.z, 6.0, 22.0)
	assert_signal_not_emitted(Events, "stone_lost")


func test_a_stone_into_a_pit_makes_no_sound() -> void:
	var pit := KillVolume.new()
	pit.add_child(CollisionShape3D.new())
	(pit.get_child(0) as CollisionShape3D).shape = BoxShape3D.new()
	((pit.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(40, 3, 40)
	pit.position = Vector3(0, 1.0, -25)
	_stage.add_child(pit)
	_stage.hands.tap(&"throw")
	await _stage.run(2.5)
	assert_signal_emitted(Events, "stone_lost")
	assert_signal_not_emitted(Events, "stone_landed")


func test_hand_in_hand_is_quieter() -> void:
	var player := _stage.player
	_stage.hands.hold(&"move_forward")
	await _stage.run(0.6)
	var alone := player.noise_radius()
	_companion_at(player.global_position + Vector3(-0.7, 0, 0))
	_stage.hands.hold(&"hand")
	await _stage.run(0.3)
	assert_true(player.bond.is_holding_hand())
	assert_lt(player.noise_radius(), alone * 0.7)
	_stage.hands.release(&"hand")
	await _stage.run(0.1)
	assert_false(player.bond.is_holding_hand())


func test_carrying_changes_what_he_can_do() -> void:
	var player := _stage.player
	var burden := _companion_at(Vector3(1, 0, 0))
	player.carry(burden)
	_stage.hands.hold(&"move_forward")
	_stage.hands.hold(&"sprint")
	await _stage.run(1.0)
	assert_almost_eq(player.locomotion.speed(), 1.9, 0.05, "no running")
	assert_lt(burden.global_position.distance_to(player.global_position), 1.5)
	_stage.hands.tap(&"dodge")
	await _stage.run(0.1)
	assert_false(player.states.is_in(&"Dodge"))
	_stage.hands.tap(&"strike")
	await _stage.run(0.1)
	assert_eq(player.diskos.attack.blow.animation, &"carry_strike")
	player.put_down()
	assert_false(player.bond.is_carrying())


func test_the_house_pulls_and_the_diskos_shelters() -> void:
	var player := _stage.player
	player.set_pull(Vector3.RIGHT, 1.0)
	await _stage.run(1.0)
	assert_gt(player.global_position.x, 0.5, "he drifts even when he stands")
	assert_lt(rad_to_deg(player.camera.yaw()), -10.0, "and his eyes follow")
	var pulled := player.pull.current_strength()
	player.diskos.spin(true)
	assert_lt(player.pull.current_strength(), pulled * 0.5)
	Events.word_sent.emit(Vector3.ZERO, true, player)
	assert_eq(player.pull.current_strength(), 0.0)


func test_a_blow_hurts_and_leaves_a_moment_of_safety() -> void:
	var player := _stage.player
	var hurtbox := player.vigour.hurtbox
	assert_true(hurtbox.receive(DamageInfo.create(20.0, &"bite", null, 0.3)))
	assert_false(hurtbox.receive(DamageInfo.create(20.0, &"bite", null, 0.3)))
	assert_almost_eq(player.vigour.ratio(), 0.8, 0.01)
	assert_true(player.states.is_in(&"Hurt"))
	await _stage.run(0.5)
	assert_true(player.states.is_in(&"Move"))


func test_uses_what_is_in_front_of_him() -> void:
	var thing := Interactable.new()
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	thing.add_child(shape)
	thing.position = Vector3(0, 1, -1.2)
	_stage.add_child(thing)
	watch_signals(thing)
	await _stage.run(0.3)
	assert_signal_emitted_with_parameters(Events, "interactable_focused", [thing])
	_stage.hands.tap(&"interact")
	await _stage.run(0.6)
	assert_signal_emit_count(thing, "used", 1)


func test_a_long_fall_hurts_and_a_short_one_does_not() -> void:
	var player := _stage.player
	player.place_at(Transform3D(Basis.IDENTITY, Vector3(0, 3.0, 0)))
	await _stage.run(1.5)
	assert_eq(player.vigour.ratio(), 1.0)
	player.place_at(Transform3D(Basis.IDENTITY, Vector3(0, 7.0, 0)))
	await _stage.run(1.8)
	assert_between(player.vigour.ratio(), 0.4, 0.85)
