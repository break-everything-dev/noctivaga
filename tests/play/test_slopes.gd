extends GutTest
## Slopes: slower uphill, stumbling when steep, never flying off a crest.


func _on_slope(degrees: float) -> TestStage:
	var stage := TestStage.new(Basis(Vector3.RIGHT, deg_to_rad(degrees)))
	add_child_autofree(stage)
	return stage


func test_climbing_is_slower_than_walking_down() -> void:
	var stage := _on_slope(25.0)
	await stage.run(0.3)
	stage.hands.hold(&"move_forward")
	await stage.run(0.8)
	var up := stage.player.locomotion.speed()
	stage.hands.release(&"move_forward")
	stage.hands.hold(&"move_back")
	await stage.run(1.2)
	assert_lt(up, 3.6)
	assert_gt(stage.player.locomotion.speed(), 4.0)
	assert_true(stage.player.is_on_floor(), "stays on the ground going down")


func test_steep_ground_makes_him_stumble_and_slide() -> void:
	var stage := _on_slope(46.0)
	await stage.run(0.8)
	assert_true(stage.player.locomotion.is_stumbling)
	assert_gt(stage.player.global_position.z, 0.3, "it carries him down")


func test_standing_on_a_mild_slope_is_still() -> void:
	var stage := _on_slope(30.0)
	await stage.run(0.3)
	var at := stage.player.global_position
	await stage.run(1.5)
	assert_lt(at.distance_to(stage.player.global_position), 0.02)
