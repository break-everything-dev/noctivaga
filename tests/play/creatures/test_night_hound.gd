extends GutTest
## Night-Hounds: what they hear, how long they hunt, and above all whether they are fair.

var _stage: CreatureStage


func before_each() -> void:
	seed(7)
	_stage = CreatureStage.new()
	add_child_autofree(_stage)


func _lone_hound(at: Vector3, degrees: float) -> NightHound:
	return _stage.put(CreatureStage.HOUND, at, degrees) as NightHound


func _is_curious(hound: NightHound) -> bool:
	return hound.senses.state != Senses.Awareness.UNAWARE


func test_hears_a_runner_but_not_a_creeper() -> void:
	# It faces away: only its ears can tell.
	var hound := _lone_hound(Vector3(0, 0, -24), 0.0)
	await _stage.run(0.3)
	_stage.hands.tap(&"crouch")
	_stage.hands.hold(&"move_left")
	await _stage.run(4.0)
	assert_eq(hound.senses.state, Senses.Awareness.UNAWARE, "a creeping man is silent")
	_stage.hands.tap(&"crouch")
	_stage.hands.release(&"move_left")
	_stage.hands.hold(&"move_right")
	_stage.hands.hold(&"sprint")
	var heard := await _stage.time_until(_is_curious.bind(hound), 4.0)
	assert_between(heard, 0.0, 3.0, "a running man is not")


func test_loses_him_after_about_eight_quiet_seconds() -> void:
	var hound := _lone_hound(Vector3(0, 0, -9), 180.0)
	await _stage.time_until(func() -> bool: return hound.is_hunting(), 8.0)
	assert_true(hound.is_hunting(), "it sees him standing right there")
	_stage.player.place_at(Transform3D(Basis.IDENTITY, Vector3(0, 0, 80)))
	var lost := await _stage.time_until(func() -> bool: return not hound.is_hunting(), 14.0)
	assert_between(lost, 7.0, 9.5)


func test_the_tell_always_comes_before_the_bite() -> void:
	_stage.keep_player_alive()
	var pack := _stage.pack(3, Vector3(0, 0, -10))
	pack.is_relentless = true
	await _stage.run(40.0)
	assert_gt(_stage.hits.size(), 3, "a man who stands still gets bitten")
	# Half a tick of grace: these are sums of ticks, and 0.6 may come out as 0.59999.
	var least := pack.tuning.tell_time * Balance.tell_time() - 0.5 / Engine.physics_ticks_per_second
	for hit in _stage.hits:
		var tell := _last_tell_of(hit["who"] as Node3D, hit["at"] as float)
		assert_gte((hit["at"] as float) - (tell["at"] as float), least)
		assert_almost_eq(hit["at"] as float, tell["lands_at"] as float, 0.2, "and says when")


func test_a_pack_never_lands_two_bites_at_once() -> void:
	_stage.keep_player_alive()
	for corner: Vector3 in [Vector3(0, 0, -12), Vector3(10, 0, 8)]:
		_stage.pack(3, corner).is_relentless = true
	await _stage.run(40.0)
	assert_gt(_stage.hits.size(), 5)
	for index in range(1, _stage.hits.size()):
		var gap := (_stage.hits[index]["at"] as float) - (_stage.hits[index - 1]["at"] as float)
		assert_gte(gap, 0.79)


func test_a_step_aside_at_the_right_time_saves_him() -> void:
	var pack := _stage.pack(1, Vector3(0, 0, -9))
	pack.is_relentless = true
	await _stage.run(0.2)
	_stage.rouse(pack)
	await _stage.time_until(func() -> bool: return not _stage.tells.is_empty(), 15.0)
	var lands_in := (_stage.tells[0]["lands_at"] as float) - _stage.clock
	await _stage.run(lands_in - 0.14)
	_stage.hands.hold(&"move_right")
	_stage.hands.tap(&"dodge")
	await _stage.run(0.8)
	assert_eq(_stage.hits.size(), 0)


func test_a_leap_from_a_ledge_comes_down_on_him() -> void:
	_stage.add_child(TestStage.block(Vector3(14, 1.4, 9), Vector3(0, 0.7, -8.5)))
	_stage.keep_player_alive()
	var pack := _stage.pack(1, Vector3(0, 1.4, -6.5))
	pack.is_relentless = true
	await _stage.run(0.2)
	_stage.rouse(pack)
	var hound := pack.hounds[0]
	var highest := [0.0]
	await _stage.time_until(
		func() -> bool:
			if hound.mover.is_flying:
				highest[0] = maxf(highest[0] as float, hound.global_position.y)
			return not _stage.hits.is_empty(),
		20.0
	)
	assert_eq(_stage.hits.size(), 1)
	assert_lt(highest[0] as float, 1.8, "it does not sail over his head")


func test_three_blows_kill_it() -> void:
	var hound := _lone_hound(Vector3(0, 0, -6), 0.0)
	await _stage.run(0.2)
	for blow in 3:
		assert_true(hound.is_alive())
		hound.hurtbox.receive(DamageInfo.create(34.0, &"blade", _stage.player, 0.35))
	assert_false(hound.is_alive())


func test_a_broken_pack_runs() -> void:
	var pack := _stage.pack(3, Vector3(0, 0, -10))
	watch_signals(pack)
	await _stage.time_until(func() -> bool: return pack.is_hunting(), 10.0)
	for hound: NightHound in pack.hounds.slice(0, 2):
		hound.hurtbox.receive(DamageInfo.create(200.0, &"blade", _stage.player))
	pack.shake(0.3)
	assert_signal_emitted(pack, "broken")
	var last := pack.hounds[0]
	await _stage.run(5.0)
	assert_gt(last.distance_to(_stage.player.global_position), 25.0)


func test_fire_holds_them_off_for_a_while() -> void:
	var fire := _stage.lamp(Vector3(0, 1, 0), 9.0, true)
	var pack := _stage.pack(3, Vector3(0, 0, -16))
	await _stage.time_until(func() -> bool: return pack.is_hunting(), 10.0)
	var nearest := [INF]
	await _stage.run(
		12.0,
		func(_time: float) -> void:
			for hound in pack.hounds:
				nearest[0] = minf(nearest[0] as float, hound.distance_to(fire.global_position))
	)
	assert_gt(nearest[0] as float, 5.0, "they circle outside")
	assert_eq(_stage.tells.size(), 0)
	await _stage.time_until(func() -> bool: return not _stage.tells.is_empty(), 40.0)
	assert_gt(_stage.tells.size(), 0, "but they do not wait for ever")


func _last_tell_of(who: Node3D, before: float) -> Dictionary:
	var last := {"at": -INF, "lands_at": -INF}
	for tell in _stage.tells:
		if tell["who"] == who and (tell["at"] as float) <= before:
			last = tell
	return last


func test_a_hound_can_be_seen_when_it_is_near() -> void:
	var near := _stage.put(CreatureStage.HOUND, Vector3(0, 0, -9)) as NightHound
	var far := _stage.put(CreatureStage.HOUND, Vector3(0, 0, -40)) as NightHound
	await _stage.run(1.5)
	var overlay := func(hound: NightHound) -> int:
		return (
			hound
			. find_children("*", "MeshInstance3D", true, false)
			. filter(func(part: MeshInstance3D) -> bool: return part.material_overlay != null)
			. size()
		)
	assert_gt(overlay.call(near) as int, 0)
	assert_eq(overlay.call(far) as int, 0)


func test_a_pack_that_is_held_back_waits() -> void:
	var pack := _stage.pack(1, Vector3(0, 0, -6))
	await _stage.run(0.2)
	pack.hold_back(3.0)
	_stage.rouse(pack)
	await _stage.run(2.9)
	assert_eq(_stage.tells.size(), 0)
	await _stage.run(6.0)
	assert_gt(_stage.tells.size(), 0)
