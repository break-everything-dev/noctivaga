extends GutTest
## Humpt Men: they wait in the dark, shrink from light, and warn before they strike.

var _stage: CreatureStage


func before_each() -> void:
	seed(11)
	_stage = CreatureStage.new()
	add_child_autofree(_stage)


func _band(at: Vector3, size: int = 3) -> HumptBand:
	var band := HumptBand.new()
	band.size = size
	band.position = at
	_stage.add_child(band)
	return band


func _rouse(band: HumptBand) -> void:
	for man in band.men:
		man.senses.alert(_stage.player.global_position, 1.0)


func _nearest(band: HumptBand) -> float:
	var nearest := INF
	for man in band.men:
		nearest = minf(nearest, man.distance_to(_stage.player.global_position))
	return nearest


func test_they_shrink_from_the_diskos_and_come_back_in_the_dark() -> void:
	var band := _band(Vector3(0, 0, -9))
	_stage.keep_player_alive()
	await _stage.run(0.2)
	_rouse(band)
	_stage.player.diskos.spin(true)
	await _stage.run(4.0)
	assert_gt(_nearest(band), 9.5, "they keep to the edge of the light")
	_stage.player.diskos.spin(false)
	await _stage.run(9.0)
	assert_lt(_nearest(band), 8.0, "and creep in when it is gone")


func test_they_creep_only_when_nobody_looks() -> void:
	# Just light enough to be seen, not enough to hurt.
	LightField.ambient = 0.08
	var band := _band(Vector3(0, 0, -13), 1)
	band.tuning = band.tuning.duplicate()
	band.tuning.throw_gap = Vector2(99, 99)
	band.tuning.rush_nerve = 2.0
	await _stage.run(0.2)
	_rouse(band)
	await _stage.run(1.0)
	var watched_from := _nearest(band)
	await _stage.run(3.0)
	assert_almost_eq(_nearest(band), watched_from, 0.6, "he stands still while he is looked at")
	_stage.player.place_at(Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	await _stage.run(4.0)
	assert_lt(_nearest(band), watched_from - 2.5, "and comes closer behind his back")


func test_every_blow_is_announced() -> void:
	_stage.keep_player_alive()
	var band := _band(Vector3(0, 0, -10))
	band.is_relentless = true
	await _stage.run(0.2)
	_rouse(band)
	await _stage.run(40.0)
	assert_gt(_stage.hits.size(), 3)
	var last := -INF
	for hit in _stage.hits:
		var at := hit["at"] as float
		var tells := _stage.tells.filter(
			func(tell: Dictionary) -> bool:
				return tell["who"] == hit["who"] and (tell["at"] as float) < at
		)
		assert_almost_eq(at, tells[-1]["lands_at"] as float, 0.25)
		assert_gt(at - (tells[-1]["at"] as float), 0.68 * Balance.tell_time())
		assert_gte(at - last, 0.75)
		last = at


func test_two_blows_bring_him_down_and_a_friend_comes() -> void:
	var band := _band(Vector3(0, 0, -7))
	await _stage.run(0.2)
	_rouse(band)
	await _stage.run(0.5)
	var victim := band.men[0]
	for blow in 2:
		assert_true(victim.is_alive())
		victim.hurtbox.receive(DamageInfo.create(34.0, &"blade", _stage.player, 0.35))
	assert_false(victim.is_alive())
	var fetched := await _stage.time_until(func() -> bool: return victim.bearer != null, 8.0)
	assert_between(fetched, 0.0, 8.0)
	var before := victim.distance_to(_stage.player.global_position)
	await _stage.run(6.0)
	assert_gt(victim.distance_to(_stage.player.global_position), before + 2.5, "dragged away")


func test_in_the_gorge_they_stand_like_rocks_while_the_light_is_up() -> void:
	var band := _band(Vector3(0, 0, -15))
	band.is_gated = true
	await _stage.run(0.2)
	_rouse(band)
	band.light_gate = 1.0
	await _stage.run(1.0)
	var places := band.men.map(func(man: HumptMan) -> Vector3: return man.global_position)
	await _stage.run(4.0)
	for index in band.men.size():
		var moved := band.men[index].global_position.distance_to(places[index] as Vector3)
		assert_lt(moved, 0.02)
	assert_eq(_stage.tells.size(), 0)
	band.light_gate = 0.0
	await _stage.run(5.0)
	assert_lt(_nearest(band), 10.0)
