extends GutTest
## The Slope and the gorge of the Fountain: the rules that a player lives by there.

var _chapter: StagedChapter


func before_all() -> void:
	SaveGame.wipe()


func after_all() -> void:
	await Game.show_title()
	SaveGame.wipe()


func _wait(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds * 60.0))
	for error: GutTrackedError in get_errors():
		if error.contains_text("Jolt Physics job system"):
			error.handled = true


func _open(checkpoint: StringName) -> void:
	await Game.goto_chapter(&"gorge", checkpoint)
	_chapter = Game.chapter as StagedChapter


func _put(x: float, z: float) -> void:
	var at := Vector3(x, 0.0, z)
	at.y = _chapter.region.height_at(at) + 0.1
	_chapter.player.place_at(Transform3D(Basis.IDENTITY, at))


## Stands the flame and keeps it standing.
func _stand_the_flame() -> void:
	var rhythm := _chapter.get(&"rhythm") as FountainRhythm
	rhythm.set_process(false)
	rhythm.phase = FountainRhythm.Phase.HIGH
	rhythm.level = 1.0


func test_the_first_blaze_warns_and_the_next_ones_leave_time_to_run() -> void:
	await _open(&"overlook")
	_stand_the_flame()
	var scorch := _chapter.get(&"scorch") as Scorch
	watch_signals(scorch)
	watch_signals(Events)
	_put(0.0, -128.0)
	assert_true(scorch.covers(_chapter.player.global_position))
	await _wait(1.5)
	assert_signal_emit_count(scorch, "warned", 1)
	assert_signal_not_emitted(Events, "player_hurt", "a warning costs nothing")
	await _wait(1.0)
	assert_signal_emit_count(Events, "player_hurt", 1)
	await _wait(1.2)
	assert_signal_emit_count(Events, "player_hurt", 1, "never two burns within two seconds")


func test_nothing_burns_outside_the_glaze_and_the_way_keeps_out_of_it() -> void:
	await _open(&"overlook")
	var scorch := _chapter.get(&"scorch") as Scorch
	for point in _chapter.auto_path.points():
		assert_false(scorch.covers(point.global_position), String(point.name))
	var glaze := _chapter.find_child("Glaze", true, false) as Decal
	assert_almost_eq(glaze.size.x, 70.0, 0.1, "the pictures are drawn for this size")
	assert_eq(scorch.reach, 33.0, "and for this reach")


func test_hard_ground_draws_farther_than_ash() -> void:
	await _open(&"brink")
	var echo := _chapter.get(&"echo") as EchoField
	var drawn: Array[float] = []
	for surface: StringName in [&"ash", &"rock"]:
		_chapter.player.footsteps.set(&"_surface", surface)
		Events.noise_made.emit(_chapter.player.global_position, 7.0, _chapter.player)
		drawn.append(((echo.get(&"_echoes") as Array).back() as EchoField.Echo).radius)
	assert_gt(drawn[1], drawn[0] * 1.3)


func test_the_beast_in_the_dark_turns_away() -> void:
	await _open(&"shelf")
	var beast := _chapter.find_child("Beast", true, false) as TurningBeast
	_put(0.0, 221.0)
	await _wait(1.0)
	assert_true(beast.get(&"_is_met") as bool)
	await _wait(16.0)
	assert_false(is_instance_valid(beast), "it has gone")
