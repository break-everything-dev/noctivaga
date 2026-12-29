extends GutTest
## The first half of the journey: what must hold in the prologue, the Redoubt, the Grey Dunes and
## the House, whatever is changed about how they look. The whole walk is the autopilot's business.

const CHAPTERS: Array[StringName] = [&"prologue", &"redoubt", &"circle", &"house"]


func before_all() -> void:
	SaveGame.wipe()


func after_all() -> void:
	await Game.show_title()
	SaveGame.wipe()


func _wait(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds * 60.0))
	_forgive_jolt()


## A whole region of stones entering the world at once can fill Jolt's queue for a moment. It says
## so and waits, which is all right.
func _forgive_jolt() -> void:
	for error: GutTrackedError in get_errors():
		if error.contains_text("Jolt Physics job system"):
			error.handled = true


func _open(id: StringName, checkpoint: StringName = &"") -> StoryChapter:
	await Game.goto_chapter(id, checkpoint)
	return Game.chapter as StoryChapter


func _put(at: Vector3) -> void:
	var player := Game.chapter.player
	var region := Region.at(get_tree(), at)
	var ground := region.height_at(at) if region != null else at.y
	player.place_at(Transform3D(Basis.IDENTITY, Vector3(at.x, ground + 0.1, at.z)))


func _episode(title: String) -> Episode:
	return Game.chapter.find_child(title, true, false) as Episode


func test_one_can_stand_at_every_checkpoint() -> void:
	for id in CHAPTERS:
		await _open(id)
		for checkpoint in Game.chapter.checkpoint_ids():
			await _open(id, checkpoint)
			await _wait(0.5)
			var player := Game.chapter.player
			var label := "%s, %s" % [id, checkpoint]
			assert_true(player.is_on_floor(), label)
			assert_gt(player.global_position.y, -20.0, label)


func test_what_was_heard_is_not_heard_again_after_a_retry() -> void:
	var chapter := await _open(&"circle", &"trough")
	chapter.mark_told(&"tower_warns")
	Game.destroyed(&"test")
	await _wait(3.0)
	chapter = Game.chapter as StoryChapter
	assert_true(chapter.has_told(&"tower_warns"))
	chapter = await _open(&"circle")
	assert_false(chapter.has_told(&"tower_warns"), "but a new beginning is one")


func test_returning_to_the_last_fire_repeats_nothing_either() -> void:
	var chapter := await _open(&"circle", &"trough")
	chapter.mark_told(&"tower_warns")
	await Game.retry()
	assert_ne(Game.chapter, chapter)
	assert_true((Game.chapter as StoryChapter).has_told(&"tower_warns"))


func test_skipping_skips_what_was_still_waiting_to_be_told() -> void:
	var chapter := await _open(&"circle", &"trough")
	Speech.stop()
	await _wait(0.2)
	var heard: Array[StringName] = []
	var note := func(line: Dictionary) -> void: heard.append(line["beat"] as StringName)
	Events.speech_started.connect(note)
	chapter.tell(&"road")
	chapter.tell(&"watcher_past")
	await _wait(0.2)
	Speech.stop()
	await _wait(0.5)
	Events.speech_started.disconnect(note)
	assert_does_not_have(heard, &"watcher_past")
	assert_has(heard, &"road")


func test_the_first_fight_is_taught_before_it_is_fought() -> void:
	var chapter := await _open(&"circle", &"throat")
	var times := {}
	var clock := func() -> float: return Engine.get_physics_frames() / 60.0
	var taught := func(id: StringName) -> void:
		if id == &"tutorial.fight":
			times["lesson"] = clock.call()
	var struck := func(_who: Node3D, _seconds: float) -> void:
		times.get_or_add("attack", clock.call())
	var spoke := func(_line: Dictionary) -> void:
		if chapter.player.hunters.is_any():
			times["line"] = clock.call()
	Events.hint_requested.connect(taught)
	Events.attack_telegraphed.connect(struck)
	Events.speech_started.connect(spoke)
	await _wait(0.5)
	_put((chapter.get_node(^"Stage/Throat").get(&"middle") as Node3D).global_position)
	var hands := AutopilotHands.new()
	hands.hold(&"move_forward", 0.5)
	for _second in 45:
		await _wait(1.0)
		if times.has("attack"):
			break
	hands.let_go()
	Events.hint_requested.disconnect(taught)
	Events.attack_telegraphed.disconnect(struck)
	Events.speech_started.disconnect(spoke)
	assert_true(times.has("lesson") and times.has("attack"), str(times))
	assert_gt((times["attack"] as float) - (times["lesson"] as float), 2.0)
	assert_false(times.has("line"), "nobody tells a story meanwhile")


func test_the_evening_never_grows_younger() -> void:
	await _open(&"prologue")
	var meadow := Game.chapter.find_child("Meadow", false) as Meadow
	var path := Game.chapter.find_child("Way") as Path3D
	Game.chapter.set(&"_farthest", 40.0)
	_put(path.to_global(path.curve.sample_baked(40.0)))
	await _wait(3.0)
	var age := meadow.age
	assert_gt(age, 0.03)
	_put(path.to_global(path.curve.sample_baked(10.0)))
	await _wait(2.0)
	assert_gte(meadow.age, age)
	assert_lt(meadow.age, age + 0.05, "and it waits for him")


func test_the_gate_has_to_be_lifted_and_then_pushed() -> void:
	await _open(&"prologue")
	var gate := Game.chapter.find_child("Gate") as MeadowGate
	_put(gate.global_position + Vector3(0.2, 0.0, 1.0))
	gate.lift(Game.chapter.player)
	await _wait(1.0)
	assert_false(gate.is_open, "lifting alone does nothing")
	var hands := AutopilotHands.new()
	hands.hold(&"move_forward")
	await _wait(0.5)
	hands.let_go()
	assert_true(gate.is_open)


func test_the_glass_finds_what_it_rests_on() -> void:
	await _open(&"redoubt")
	var glass := Game.chapter.find_child("Glass", false) as GreatSpyGlass
	watch_signals(glass)
	var place := glass.call(&"_place_of", glass.targets[1]) as Vector2
	glass.set(&"_heading", place + Vector2(1.5, 0.0))
	glass.open(null)
	await _wait(2.0)
	assert_signal_emitted_with_parameters(glass, "found", [glass.targets[1].id])
	glass.close()


func test_every_place_of_the_glass_is_in_reach_of_it() -> void:
	await _open(&"redoubt")
	var glass := Game.chapter.find_child("Glass", false) as GreatSpyGlass
	for target in glass.targets:
		var place := glass.call(&"_place_of", target) as Vector2
		assert_between(place.y, -29.0, 8.0, String(target.id))
		assert_false(Speech.beat_lines(&"redoubt", target.id).is_empty(), String(target.id))


func test_the_land_wakes_when_the_ear_does() -> void:
	await _open(&"circle", &"vale_middle")
	await _wait(0.5)
	var scene := _episode("UnderTheEar")
	assert_true(scene.is_awake)
	var ear := scene.get(&"ear") as WatcherEar
	assert_true(ear.is_listening, "it still listens after a retry")
	ear.stir = 0.99
	ear.alertness = WatcherEar.Alertness.QUIVERING
	Events.noise_made.emit(Game.chapter.player.global_position, 40.0, Game.chapter.player)
	await _wait(0.5)
	assert_true(Game.chapter.has_flag(&"caught_by_ear"))
	assert_true(SaveGame.recall(&"caught_by_ear", false) as bool, "chapter 7 will ask")
	assert_gt(
		Game.chapter.player.hunters.near(Game.chapter.player.global_position, 200.0).size(), 0
	)


func test_turning_from_the_first_call_and_following_it_are_remembered() -> void:
	for way: Array in [["RightWay", &"refused_first_call"], ["WrongWay", &"followed_first_call"]]:
		await _open(&"house", &"fire_gate")
		var fork := _episode("FirstCall") as Fork
		_put((fork.get_node(way[0] as String) as Node3D).global_position)
		await _wait(0.5)
		assert_true(Game.chapter.has_flag(way[1] as StringName), way[0] as String)


func test_a_youth_who_is_not_reached_is_lost() -> void:
	await _open(&"house", &"hill")
	var hill := _episode("Hill")
	(hill.get(&"corin") as Sleepwalker).went_in.emit()
	await _wait(0.2)
	assert_true(SaveGame.recall(&"youth_lost", false) as bool)
	assert_false(SaveGame.recall(&"youth_saved", true) as bool)


func test_whoever_goes_in_does_not_come_out() -> void:
	await _open(&"house", &"hill")
	watch_signals(Events)
	var door := _episode("Hill").get(&"door") as Area3D
	_put(door.global_position)
	await _wait(0.4)
	assert_signal_emitted_with_parameters(Events, "player_destroyed", [&"house"])
	await _wait(3.0)


func test_every_scene_of_the_redoubt_begins_at_its_own_checkpoint() -> void:
	var chapter: RedoubtChapter = autofree(
		(load("res://src/chapters/redoubt/redoubt.tscn") as PackedScene).instantiate()
	)
	var checkpoints := chapter.find_children("*", "Checkpoint", true, false)
	assert_eq(chapter.scenes.size(), checkpoints.size())
	for index in checkpoints.size():
		assert_eq(chapter.index_of_scene((checkpoints[index] as Checkpoint).id), index)
	assert_eq(chapter.index_of_scene(&""), 0)
