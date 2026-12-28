extends GutTest
## A whole fight against the sparring foe, by hand and by autopilot.

const FOE := preload("res://src/chapters/arena/sparring_foe.tscn")

var _stage: TestStage


func before_each() -> void:
	_stage = TestStage.new()
	add_child_autofree(_stage)
	watch_signals(Events)
	await _stage.run(0.3)


func after_each() -> void:
	Settings.reset()


func _add_foe(at: Vector3) -> SparringFoe:
	var foe: SparringFoe = FOE.instantiate()
	foe.position = at
	_stage.add_child(foe)
	return foe


func _wake(foe: SparringFoe) -> void:
	(foe.get_node("Senses") as Senses).alert(_stage.player.global_position, 1.0)


func test_a_blow_is_always_announced_before_it_lands() -> void:
	_wake(_add_foe(Vector3(0, 0, -7)))
	var announced := [-1.0]
	var hurt := [-1.0]
	var watch := func(t: float) -> void:
		if announced[0] < 0.0 and get_signal_emit_count(Events, "attack_telegraphed") > 0:
			announced[0] = t
		if hurt[0] < 0.0 and get_signal_emit_count(Events, "player_hurt") > 0:
			hurt[0] = t
	await _stage.run(3.0, watch)
	assert_gt(announced[0] as float, 0.0)
	assert_gt((hurt[0] as float) - (announced[0] as float), 0.55)
	assert_almost_eq(_stage.player.vigour.ratio(), 0.82, 0.01)


func test_a_roll_on_the_tell_gets_through_unhurt() -> void:
	_wake(_add_foe(Vector3(0, 0, -7)))
	await _stage.time_until(
		func() -> bool: return get_signal_emit_count(Events, "attack_telegraphed") > 0
	)
	await _stage.run(0.5)
	_stage.hands.hold(&"move_right")
	_stage.hands.tap(&"dodge")
	await _stage.run(0.6)
	assert_signal_not_emitted(Events, "player_hurt")


func test_three_blows_fell_it() -> void:
	var foe := _add_foe(Vector3(0, 0, -1.7))
	for blow in 3:
		_stage.hands.tap(&"strike")
		await _stage.run(0.32)
	assert_true((foe.get_node("Health") as Health).is_depleted())


func test_the_autopilot_wins_against_two() -> void:
	var fighter := AutopilotFighter.new()
	fighter.setup(_stage.hands, AutopilotLegs.new(_stage.hands))
	_stage.add_child(fighter)
	var foes: Array[SparringFoe] = [_add_foe(Vector3(3, 0, -8)), _add_foe(Vector3(-3, 0, -9))]
	for foe in foes:
		_wake(foe)
	var player := _stage.player
	await _stage.run(20.0, func(_t: float) -> void: fighter.act(player, TestStage.TICK))
	assert_eq(get_tree().get_nodes_in_group(&"creature").size(), 0, "both are down")
	assert_gt(player.vigour.ratio(), 0.4, "and he is not much the worse for it")
