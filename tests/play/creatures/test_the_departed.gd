extends GutTest
## Creatures that were killed or driven off are taken away. No chapter may ask after them then: in
## a released build a call on something that is gone ends the game.


func after_each() -> void:
	await Game.show_title()


func after_all() -> void:
	SaveGame.wipe()


func test_every_chapter_goes_on_without_its_creatures(
	id: StringName = use_parameters(Game.chapter_ids())
) -> void:
	await Game.goto_chapter(id)
	assert_not_null(Game.chapter)
	await wait_physics_frames(30)
	var taken := 0
	for creature: Creature in get_tree().get_nodes_in_group(Creature.GROUP):
		if creature is HumptMan or creature is NightHound:
			creature.departed.emit(creature)
			creature.queue_free()
			taken += 1
	gut.p("%s: %d taken away" % [id, taken])
	await wait_physics_frames(120)
	assert_not_null(Game.chapter, "still on stage")
