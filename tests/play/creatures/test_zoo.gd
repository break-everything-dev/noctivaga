extends GutTest
## Every pen opens, and leaving one, by its gate or by skipping it, leaves nothing behind.


func after_all() -> void:
	SaveGame.wipe()
	await Game.show_title()


func test_every_pen_opens_and_runs() -> void:
	await Game.goto_chapter(&"zoo", &"")
	for pen: StringName in Game.chapter.checkpoint_ids():
		await Game.goto_chapter(&"zoo", pen)
		assert_eq(Game.chapter.get("pen").get("player"), Game.chapter.player, str(pen))
		await wait_physics_frames(90)
	assert_push_error_count(0)


func test_skipping_an_encounter_gives_back_sound_and_calm() -> void:
	await Game.goto_chapter(&"zoo", &"silent")
	var silent := get_tree().get_first_node_in_group(Creature.GROUP) as SilentOne
	silent.place_at(
		Transform3D(Basis.IDENTITY, Game.chapter.player.global_position + Vector3(4, 0, 0))
	)
	await wait_physics_frames(90)
	assert_gt(Game.chapter.player.pull.dread, 0.5)
	await Game.skip_encounter()
	await wait_physics_frames(90)
	assert_false(is_instance_valid(silent))
	assert_eq(Game.chapter.player.pull.dread, 0.0)
	var bus := AudioServer.get_bus_index(&"World")
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), 0.0, 0.5)
