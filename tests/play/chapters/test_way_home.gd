extends GutTest
## The second half of the journey: what must hold from the Slope to the Fields, whatever is changed
## about how it looks. The whole walk is the autopilot's business.

const CHAPTERS: Array[StringName] = [&"gorge", &"lesser", &"homeward", &"last_mile", &"last_road"]


func before_all() -> void:
	SaveGame.wipe()


func after_all() -> void:
	await Game.show_title()
	SaveGame.wipe()


func _wait(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds * 60.0))
	# A region entering the world at once can fill Jolt's queue for a moment. It says so and waits.
	for error: GutTrackedError in get_errors():
		if error.contains_text("Jolt Physics job system"):
			error.handled = true


func _open(id: StringName, checkpoint: StringName = &"") -> StagedChapter:
	await Game.goto_chapter(id, checkpoint)
	return Game.chapter as StagedChapter


func _put(at: Vector3) -> void:
	var region := Region.at(get_tree(), at)
	var ground := region.height_at(at) if region != null else at.y
	Game.chapter.player.place_at(Transform3D(Basis.IDENTITY, Vector3(at.x, ground + 0.1, at.z)))


func _part(title: String) -> Node:
	return Game.chapter.find_child(title, true, false)


func test_one_can_stand_at_every_checkpoint() -> void:
	for id in CHAPTERS:
		await _open(id)
		for checkpoint in Game.chapter.checkpoint_ids():
			await _open(id, checkpoint)
			await _wait(0.5)
			var label := "%s, %s" % [id, checkpoint]
			assert_true(Game.chapter.player.is_on_floor(), label)


func test_the_fountain_always_leaps_again() -> void:
	var rhythm := FountainRhythm.new()
	add_child_autofree(rhythm)
	var from := rhythm.leaps
	var highest := 0.0
	for index in roundi(rhythm.length() * 60.0 * 2.0):
		await wait_physics_frames(1)
		highest = maxf(highest, rhythm.level)
	assert_gt(rhythm.leaps, from)
	assert_gt(highest, 0.95)
	assert_lte(rhythm.until_leap(), rhythm.length())


func test_the_sleeper_forgives_a_step_and_not_a_racket() -> void:
	await _open(&"lesser")
	var sleeper := Game.chapter.get(&"sleeper") as Sleeper
	watch_signals(sleeper)
	Events.noise_made.emit(sleeper.global_position, 3.0, Game.chapter.player)
	await _wait(0.5)
	assert_lt(sleeper.stir, sleeper.first_warning)
	watch_signals(Events)
	for index in 40:
		if get_signal_emit_count(Events, "player_destroyed") > 0:
			break
		Events.noise_made.emit(sleeper.global_position, 40.0, Game.chapter.player)
		await _wait(0.1)
	assert_signal_emitted_with_parameters(Events, "player_destroyed", [&"sleeper"])
	await _wait(3.0)


func test_she_is_in_his_arms_wherever_the_last_mile_begins() -> void:
	await _open(&"last_mile")
	for checkpoint in Game.chapter.checkpoint_ids():
		await _open(&"last_mile", checkpoint)
		await _wait(0.5)
		assert_true(Game.chapter.player.bond.is_carrying(), String(checkpoint))


func test_the_ring_waits_for_him() -> void:
	await _open(&"last_mile", &"choir")
	await _wait(1.0)
	var ring := Game.chapter.get(&"ring") as ChoirRing
	assert_true(ring.holds(Game.chapter.player.global_position))
	await _wait(12.0)
	assert_true(ring.holds(Game.chapter.player.global_position), "it does not go without him")


func test_nobody_runs_before_the_knock() -> void:
	var chapter := await _open(&"last_road", &"vapour")
	await _wait(1.0)
	assert_true((chapter.player.input.get(&"_forbidden") as Dictionary).has(&"sprint"))
	var valley := chapter.find_child("Valley", false, false) as LastRoadValley
	assert_false(valley.edge.disabled)


## Whoever simply pushes the stick forward must not leave her on her last way.
func test_he_stays_beside_her_whatever_he_does_with_the_stick() -> void:
	var chapter := await _open(&"last_road")
	var valley := chapter.find_child("Valley", false, false) as LastRoadValley
	var bier := valley.bier
	# Past the two scenes at the beginning, to where the Road begins to move.
	chapter.player.place_at(bier.global_transform.translated_local(Vector3(-1.5, 0.1, 0.6)))
	for index in 60:
		for scene in chapter.find_children("*", "Sequence", true, false):
			(scene as Sequence).skip()
		chapter.set_flag(&"at_her_head")
		await _wait(0.2)
		if bier.wanted_speed > 0.0:
			break
	chapter.player.place_at(bier.global_transform.translated_local(Vector3(-1.5, 0.1, 0.6)))
	var hands := AutopilotHands.new()
	hands.hold(&"move_forward")
	for second in 12:
		await _wait(1.0)
		var his := bier.global_transform.affine_inverse() * chapter.player.global_position
		assert_between(his.z, -1.6, 2.4, "after %d s" % second)
	hands.let_go()


func test_the_crowd_opens_for_him() -> void:
	var chapter := await _open(&"last_road")
	var crowd := _part("Crowd") as Parting
	var line := crowd.line.curve
	crowd.player = chapter.player
	crowd.press_in(60.0, 120.0)
	await _wait(5.0)
	assert_lt(_nearest(crowd, crowd.line.to_global(line.sample_baked(95.0))), 1.8, "they press in")
	for metre in range(50, 112, 1):
		chapter.player.global_position = crowd.line.to_global(line.sample_baked(metre))
		await _wait(0.16)
		assert_gt(_nearest(crowd, chapter.player.global_position), 0.9, "at %d m" % metre)


func _nearest(crowd: Parting, to: Vector3) -> float:
	var nearest := INF
	for spot in crowd.spots:
		nearest = minf(nearest, (spot - to).slide(Vector3.UP).length())
	return nearest


## The last scene is the first one over again. Whoever moves a gate has to move two.
func test_the_fields_are_the_first_meadow_to_the_metre() -> void:
	await _open(&"prologue")
	var places: Array[Transform3D] = []
	for title: String in ["Mirdath", "Gate"]:
		places.append((_part(title) as Node3D).global_transform)
	var start := Game.chapter.player.global_position
	var way := (_part("Way") as Path3D).curve
	var late := Game.chapter.get(&"late_at") as float
	await _open(&"last_road", &"fields")
	for index in 2:
		var there := (_part(["Naani", "Gate"][index] as String) as Node3D).global_transform
		assert_almost_eq(there.origin, places[index].origin, Vector3.ONE * 0.05)
		assert_almost_eq(there.basis.z, places[index].basis.z, Vector3.ONE * 0.01)
	assert_lt(Game.chapter.player.global_position.distance_to(start), 1.0)
	var again := (_part("Way") as Path3D).curve
	for metre in range(0, 130, 10):
		var here := again.sample_baked(metre).slide(Vector3.UP)
		assert_almost_eq(here, way.sample_baked(metre).slide(Vector3.UP), Vector3.ONE * 0.05)
	assert_eq(late, LastRoadFields._LATE_AT)
