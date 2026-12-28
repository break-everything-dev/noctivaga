extends GutTest
## The Diskos in the hand: chain, buffer, cancel, roar, charge, light and noise.

const DUMMY := preload("res://src/chapters/arena/dummy.tscn")

var _stage: TestStage
var _diskos: Diskos
var _swings: Array[int]
var _noises: Array[float]


func before_each() -> void:
	_stage = TestStage.new()
	add_child_autofree(_stage)
	_diskos = _stage.player.diskos
	_swings = []
	_noises = []
	_diskos.swung.connect(func(index: int) -> void: _swings.append(index))
	Events.noise_made.connect(_on_noise)
	await _stage.run(0.3)


func after_each() -> void:
	Events.noise_made.disconnect(_on_noise)


func _on_noise(_at: Vector3, radius: float, _source: Node) -> void:
	_noises.append(radius)


func _add_dummy(at: Vector3) -> Node3D:
	var dummy: Node3D = DUMMY.instantiate()
	dummy.position = at
	_stage.add_child(dummy)
	return dummy


func test_three_taps_make_three_different_blows() -> void:
	for tap in 3:
		_stage.hands.tap(&"strike")
		await _stage.run(0.3)
	await _stage.run(0.6)
	assert_eq(_swings, [0, 1, 2] as Array[int])
	assert_almost_eq(_diskos.charge, 88.0, 1.0, "four for each blow")


func test_a_pause_starts_the_chain_again() -> void:
	_stage.hands.tap(&"strike")
	await _stage.run(1.0)
	_stage.hands.tap(&"strike")
	await _stage.run(0.4)
	assert_eq(_swings, [0, 0] as Array[int])


func test_a_dodge_cancels_the_settling_but_not_the_swing() -> void:
	_stage.hands.tap(&"strike")
	var attack := _diskos.attack
	await _stage.time_until(func() -> bool: return attack.phase == Attack.Phase.SWING)
	_stage.hands.tap(&"dodge")
	await _stage.run(0.05)
	assert_true(_stage.player.states.is_in(&"Strike"))
	await _stage.run(0.12)
	assert_true(_stage.player.states.is_in(&"Dodge"), "remembered until the swing is over")


func test_a_blow_lands_once_and_turns_to_the_foe() -> void:
	var dummy := _add_dummy(Vector3(1.4, 0.0, -1.2))
	var health := dummy.get_node("Health") as Health
	_stage.hands.tap(&"strike")
	await _stage.run(0.6)
	assert_almost_eq(health.current, 66.0, 0.1)
	var to_foe := (dummy.global_position - _stage.player.global_position).normalized()
	assert_gt(to_foe.dot(-_stage.player.global_basis.z), 0.9)


func test_the_plain_blade_does_half_damage() -> void:
	var health := _add_dummy(Vector3(0, 0, -1.6)).get_node("Health") as Health
	_diskos.charge = 0.0
	_stage.hands.tap(&"strike")
	await _stage.run(0.5)
	assert_almost_eq(health.current, 83.0, 0.1)


func test_holding_strike_roars() -> void:
	var near := _add_dummy(Vector3(0, 0, -5)).get_node("Health") as Health
	_stage.hands.hold(&"strike")
	await _stage.run(1.2)
	_stage.hands.release(&"strike")
	assert_almost_eq(_diskos.charge, 65.0, 1.5)
	assert_lt(near.current, 100.0)
	assert_has(_noises, 45.0)
	assert_eq(_swings.size(), 0, "no blow was wasted on the way")


func test_spinning_gives_light_and_noise_and_costs_charge() -> void:
	var player := _stage.player
	assert_almost_eq(player.exposure(), 0.0, 0.01)
	_stage.hands.tap(&"spin")
	await _stage.run(1.0)
	assert_true(_diskos.spinning)
	assert_gt(player.exposure(), 0.7)
	assert_has(_noises, 28.0)
	assert_almost_eq(_diskos.charge, 94.0, 1.0)
	_stage.hands.tap(&"spin")
	await _stage.run(1.0)
	assert_almost_eq(player.exposure(), 0.0, 0.01)


func test_the_spin_can_be_held_instead() -> void:
	Settings.set_value(&"controls.spin_mode", "hold")
	_stage.hands.hold(&"spin")
	await _stage.run(0.3)
	assert_true(_diskos.spinning)
	_stage.hands.release(&"spin")
	await _stage.run(0.3)
	assert_false(_diskos.spinning)
	Settings.reset()


func test_one_press_wakes_it_again_after_it_stopped_by_itself() -> void:
	_stage.hands.tap(&"spin")
	await _stage.run(0.3)
	_diskos.spin(false)
	await _stage.run(0.3)
	assert_false(_diskos.spinning)
	_stage.hands.tap(&"spin")
	await _stage.run(0.3)
	assert_true(_diskos.spinning)


func test_an_empty_disc_stops_and_recovers() -> void:
	_diskos.charge = 1.0
	_diskos.spin(true)
	await _stage.run(0.5)
	assert_false(_diskos.spinning)
	_diskos.spin(true)
	assert_false(_diskos.spinning, "nothing left to wake it with")
	await _stage.run(3.0)
	assert_between(_diskos.charge, 8.0, 12.0)
