extends GutTest
## Naani's company: near but never in the way, first to hear, never lost, and hard to lose.

const NAANI := "res://src/companion/naani.tscn"

var _stage: CreatureStage
var _naani: Naani


func before_each() -> void:
	seed(9)
	_stage = CreatureStage.new()
	add_child_autofree(_stage)
	_naani = _stage.put(NAANI, Vector3(-1.4, 0, 0.8)) as Naani
	Speech.stop()
	await _stage.run(0.3)


func _apart() -> float:
	return _naani.global_position.distance_to(_stage.player.global_position)


## Leads the player along these points through real input and calls [param each] every tick.
func _walk(points: Array[Vector3], push: float, each: Callable) -> void:
	var legs := AutopilotLegs.new(_stage.hands)
	for point in points:
		var arrived := func() -> bool:
			legs.go(_stage.player, point, push, TestStage.TICK)
			each.call()
			return (point - _stage.player.global_position).length() < 1.5
		assert_gt(await _stage.time_until(arrived, 40.0), 0.0, "he gets to %s" % point)
	legs.stop()


func test_keeps_up_over_two_hundred_metres_of_obstacles() -> void:
	# Walls with gaps, posts and a narrow lane: a course that a straight line cannot do.
	for index in 5:
		var z := -14.0 - index * 16.0
		var gap := 6.0 if index % 2 == 0 else -6.0
		_stage.add_child(TestStage.block(Vector3(30, 3, 1), Vector3(gap - 17.5, 1.5, z)))
		_stage.add_child(TestStage.block(Vector3(30, 3, 1), Vector3(gap + 17.5, 1.5, z)))
		_stage.add_child(TestStage.block(Vector3(1.2, 3, 1.2), Vector3(0, 1.5, z - 7.0)))
	for x: float in [-1.4, 1.4]:
		_stage.add_child(TestStage.block(Vector3(1, 3, 8), Vector3(20 + x, 1.5, -88)))
	var points: Array[Vector3] = []
	for index in 5:
		var gap := 6.0 if index % 2 == 0 else -6.0
		points.append(Vector3(gap, 0, -14.0 - index * 16.0 + 3.0))
		points.append(Vector3(gap, 0, -14.0 - index * 16.0 - 3.0))
	points.append_array(
		[Vector3(20, 0, -82), Vector3(20, 0, -96), Vector3(40, 0, -95), Vector3(40, 0, -40)]
	)
	var farthest := [0.0]
	await _walk(points, 1.0, func() -> void: farthest[0] = maxf(farthest[0] as float, _apart()))
	gut.p("farthest: %.1f m" % (farthest[0] as float))
	assert_lt(farthest[0] as float, 8.0)
	await _stage.run(2.5)
	assert_lt(_apart(), 3.0)


func test_walks_beside_him_on_the_left() -> void:
	_stage.hands.hold(&"move_forward")
	await _stage.run(4.0)
	var place := _stage.player.to_local(_naani.global_position)
	assert_lt(place.x, -0.7)
	assert_between(place.z, -0.5, 2.2)
	assert_almost_eq(_naani.locomotion.speed(), _stage.player.locomotion.speed(), 0.4)


func test_steps_out_of_his_way() -> void:
	_naani.set_following(false)
	_naani.place_at(Transform3D(Basis.IDENTITY, Vector3(0.1, 0, -4)))
	_naani.set_following(true)
	_stage.hands.hold(&"move_forward", 0.6)
	var nearest := [INF]
	await _stage.run(4.0, func(_t: float) -> void: nearest[0] = minf(nearest[0] as float, _apart()))
	assert_gt(nearest[0] as float, 0.6)


func test_stands_still_when_he_only_turns_round() -> void:
	await _stage.run(1.0)
	var place := _naani.global_position
	for turn in 4:
		_stage.hands.hold(&"look_left")
		await _stage.run(0.5)
	assert_lt(_naani.global_position.distance_to(place), 0.8)


func test_hand_in_hand_she_keeps_her_place_without_jitter() -> void:
	_stage.hands.hold(&"hand")
	await _stage.run(0.2)
	assert_true(_naani.states.is_in(&"Hand"))
	_stage.hands.hold(&"move_forward")
	await _stage.run(1.5)
	var worst := [0.0, 0.0]
	var last := [_stage.player.to_local(_naani.global_position)]
	await _stage.run(
		3.0,
		func(_t: float) -> void:
			var now := _stage.player.to_local(_naani.global_position)
			var anchor := _stage.player.bond.hand_offset
			worst[0] = maxf(worst[0] as float, (now - anchor).length())
			worst[1] = maxf(worst[1] as float, now.distance_to(last[0] as Vector3))
			last[0] = now
	)
	assert_lt(worst[0] as float, 0.3, "near his hand")
	assert_lt(worst[1] as float, 0.02, "and steady")
	_stage.hands.release(&"hand")
	await _stage.run(0.2)
	assert_true(_naani.states.is_in(&"Follow"))


func test_hears_hounds_long_before_he_can_see_them() -> void:
	watch_signals(_naani.ears)
	watch_signals(Events)
	_stage.pack(3, Vector3(-38, 0, -6))
	await _stage.run(1.0)
	assert_signal_emit_count(_naani.ears, "warned", 1)
	await _stage.run(4.0)
	var spoken: Array[String] = []
	for index: int in get_signal_emit_count(Events, "speech_started"):
		var line := get_signal_parameters(Events, "speech_started", index)[0] as Dictionary
		spoken.append(String(line["id"] as StringName))
	assert_eq(spoken.size(), 2, str(spoken))
	assert_eq(spoken[0], "naani_hears_hound_03", "there are three of them")
	assert_string_starts_with(spoken[1], "naani_left")


func test_pulls_him_down_and_lets_him_up_when_he_wants_to_go() -> void:
	_stage.hands.hold(&"hand")
	await _stage.run(0.3)
	_stage.put(CreatureStage.HOUND, Vector3(4, 0, -17), 0.0)
	await _stage.run(1.0)
	assert_eq(_stage.player.stance, Player.Stance.CROUCH)
	assert_true(_naani.is_crouched)
	_stage.hands.hold(&"move_back")
	await _stage.run(1.4)
	assert_eq(_stage.player.stance, Player.Stance.STAND)


func test_breaks_off_a_blow_that_he_cannot_see() -> void:
	_stage.player.vigour.current = 30.0
	_naani.aid._ready_in = 0.0
	var pack := _stage.pack(1, Vector3(6, 0, 8))
	pack.is_relentless = true
	await _stage.run(0.2)
	_stage.rouse(pack)
	await _stage.time_until(func() -> bool: return not _stage.tells.is_empty(), 15.0)
	await _stage.run(1.4)
	assert_eq(_stage.hits.size(), 0)
	assert_lt(pack.hounds[0].health.current, 100.0, "her stone struck it")


func test_caught_she_can_be_freed_with_one_blow() -> void:
	watch_signals(_naani)
	var hound := _stage.put(CreatureStage.HOUND, Vector3(-3, 0, 3)) as NightHound
	await _stage.run(0.3)
	assert_true(_naani.seize(hound))
	await _stage.run(5.0)
	assert_true(_naani.states.is_in(&"Held"))
	assert_true(hound.states.is_in(&"Hold"))
	hound.hurtbox.receive(DamageInfo.create(34.0, &"blade", _stage.player, 0.35))
	await _stage.run(0.2)
	assert_false(_naani.states.is_in(&"Held"))
	assert_signal_emitted(_naani, "freed")
	assert_false(_naani.seize(hound), "and not again at once")


func test_can_be_carried_and_laid_down() -> void:
	_naani.collapse()
	await _stage.run(1.0)
	_stage.player.carry(_naani)
	_stage.hands.hold(&"move_forward")
	await _stage.run(2.0)
	assert_true(_naani.states.is_in(&"Carried"))
	assert_lt(_apart(), 1.5)
	_stage.player.put_down()
	await _stage.run(0.5)
	assert_true(_naani.states.is_in(&"Lie"))
	assert_almost_eq(_naani.global_position.y, 0.0, 0.1)


func test_comes_back_unseen_when_she_was_held_up() -> void:
	# A pen with no way out.
	_naani.place_at(Transform3D(Basis.IDENTITY, Vector3(0, 0, 40)))
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var size := Vector3(0.5, 3, 5) if side.x != 0.0 else Vector3(5, 3, 0.5)
		_stage.add_child(TestStage.block(size, Vector3(0, 1.5, 40) + side * 2.5))
	_stage.hands.hold(&"move_forward")
	var was_seen := [false]
	var back := await _stage.time_until(
		func() -> bool:
			if _apart() < 12.0 and PlayerView.sees(_naani, 35.0):
				was_seen[0] = true
			return _apart() < 9.0,
		12.0
	)
	assert_between(back, 0.0, 12.0)
	assert_false(was_seen[0] as bool)


func test_their_palms_meet_while_they_walk() -> void:
	if _naani.animator.skeleton == null:
		pending("needs Naani's model")
		return
	var his: Skeleton3D = (
		_stage.player.animator.model.find_children("*", "Skeleton3D", true, false)[0]
	)
	_stage.hands.hold(&"hand")
	_stage.hands.hold(&"move_forward")
	await _stage.run(1.5)
	var palms: Dictionary[String, Vector3] = {}
	var note := func(body: Skeleton3D, bone: String) -> void:
		var pose := body.get_bone_global_pose(body.find_bone(bone))
		palms[bone] = body.global_transform * pose.origin
	var his_arm := his.find_children("*", "ArmReach", false, false)[0] as ArmReach
	var her_arm: ArmReach
	for arm: ArmReach in _naani.find_children("*", "ArmReach", true, false):
		if arm.get_root_bone_name(0) == "upperarm_r":
			her_arm = arm
	his_arm.modification_processed.connect(note.bind(his, "hand_l"))
	her_arm.modification_processed.connect(note.bind(_naani.animator.skeleton, "hand_r"))
	await _stage.run(0.2)
	var worst := [0.0]
	await _stage.run(
		2.0,
		func(_t: float) -> void:
			worst[0] = maxf(worst[0] as float, palms["hand_l"].distance_to(palms["hand_r"]))
	)
	gut.p("palms at most %.3f m apart" % (worst[0] as float))
	assert_lt(worst[0] as float, 0.05)


func test_a_pack_goes_for_her_only_when_she_has_strayed() -> void:
	_stage.keep_player_alive()
	var pack := _stage.pack(3, Vector3(0, 0, -9))
	pack.is_relentless = true
	pack.tuning = pack.tuning.duplicate()
	pack.tuning.stray_chance = 1.0
	pack.tuning.stray_rest = 0.0
	await _stage.run(0.2)
	_stage.rouse(pack)
	var quarries: Dictionary[Node3D, int] = {}
	var note := func(creature: Node3D, _seconds: float) -> void:
		var quarry := (creature as Creature).quarry
		quarries[quarry] = quarries.get(quarry, 0) + 1
	Events.attack_telegraphed.connect(note)
	await _stage.run(20.0)
	assert_eq(quarries.get(_naani, 0), 0, "beside him she is not worth the risk")
	_naani.set_following(false)
	_naani.place_at(Transform3D(Basis.IDENTITY, _stage.player.global_position + Vector3(8, 0, 0)))
	await _stage.run(20.0)
	Events.attack_telegraphed.disconnect(note)
	assert_gt(quarries.get(_naani, 0), 0, "alone she is")
