extends GutTest
## Giants: a round that can be timed, a sight that can be dodged, a blow that can be seen coming.

const GIANT := "res://src/creatures/giant/giant.tscn"

var _stage: CreatureStage


func before_each() -> void:
	seed(5)
	_stage = CreatureStage.new()
	add_child_autofree(_stage)


func _giant(at: Vector3, degrees: float = 0.0) -> Giant:
	return _stage.put(GIANT, at, degrees) as Giant


func test_walks_his_round_and_pauses() -> void:
	var giant := _giant(Vector3(-10, 0, -30))
	for x: float in [-10.0, 10.0]:
		var place := Marker3D.new()
		place.position = Vector3(x, 0, -30)
		_stage.add_child(place)
		giant.work_places.append(place)
	var paused := [0.0]
	var right := [0.0]
	await _stage.run(
		30.0,
		func(_time: float) -> void:
			paused[0] += TestStage.TICK if giant.mover.speed() < 0.1 else 0.0
			right[0] = maxf(right[0] as float, giant.global_position.x)
	)
	assert_gt(right[0] as float, 7.0, "he gets there")
	assert_gt(paused[0] as float, 6.0, "and stops for a while")


func test_sees_in_front_and_not_behind() -> void:
	var front := _giant(Vector3(0, 0, -15), 180.0)
	var back := _giant(Vector3(12, 0, -15), 0.0)
	# Lit enough to be made out, not enough to be seen shining from afar.
	_stage.lamp(Vector3(0, 2, 5), 8.0)
	await _stage.run(4.0)
	assert_ne(front.senses.state, Senses.Awareness.UNAWARE)
	assert_eq(back.senses.state, Senses.Awareness.UNAWARE)


func test_the_blow_takes_long_and_misses_a_man_who_moves() -> void:
	var giant := _giant(Vector3(0, 0, -9), 180.0)
	giant.senses.alert(_stage.player.global_position, 1.0)
	await _stage.time_until(func() -> bool: return not _stage.tells.is_empty(), 12.0)
	assert_gt((_stage.tells[0]["lands_at"] as float) - _stage.clock, 1.2)
	await _stage.run(0.5)
	_stage.hands.hold(&"move_right")
	await _stage.run(1.5)
	assert_eq(_stage.hits.size(), 0)


func test_the_roar_makes_him_reel() -> void:
	var giant := _giant(Vector3(0, 0, -6), 180.0)
	await _stage.run(0.2)
	_stage.player.diskos.roar()
	await _stage.run(0.2)
	assert_true(giant.is_reeling())
	assert_true(giant.is_alive())
	await _stage.run(4.0)
	assert_false(giant.is_reeling())
