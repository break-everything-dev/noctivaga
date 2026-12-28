extends GutTest
## The real body: do feet stay where they are put, do steps sound when they land, and does the
## blade pass through the space it strikes while it strikes?

var _stage: TestStage
var _skeleton: Skeleton3D


func before_each() -> void:
	_stage = TestStage.new()
	add_child_autofree(_stage)
	_skeleton = _stage.player.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	await _stage.run(0.4)


func _bone_position(bone: String) -> Vector3:
	var pose := _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))
	return _skeleton.global_transform * pose.origin


## Mean speed of the left foot over the ground while it carries him, in m/s.
func _measure_slide() -> float:
	var heights := PackedFloat32Array()
	var speeds := PackedFloat32Array()
	var last := _bone_position("ball_l")
	for tick in 90:
		await get_tree().process_frame
		var now := _bone_position("ball_l")
		heights.append(now.y)
		speeds.append((now - last).length() / TestStage.TICK)
		last = now
	var sorted := heights.duplicate()
	sorted.sort()
	var planted: Array[float] = []
	for index in heights.size():
		if heights[index] < sorted[0] + 0.015:
			planted.append(speeds[index])
	planted.sort()
	return planted[planted.size() / 2]


func test_feet_do_not_skate() -> void:
	for held: Array in [[&"walk"], [], [&"sprint"]]:
		_stage.hands.let_go()
		await _stage.run(0.4)
		_stage.hands.hold(&"move_forward")
		for action: StringName in held:
			_stage.hands.hold(action)
		await _stage.run(1.2)
		var speed := _stage.player.locomotion.speed()
		assert_lt(await _measure_slide(), speed * 0.2, "at %.1f m/s" % speed)


func test_steps_sound_when_feet_land() -> void:
	var heights: Array[float] = []
	var note := func(_surface: StringName, is_left: bool) -> void:
		heights.append(_bone_position("ball_l" if is_left else "ball_r").y)
	_stage.player.footsteps.stepped.connect(note)
	_stage.hands.hold(&"move_forward")
	await _stage.run(3.0)
	assert_between(heights.size(), 7, 9, "a jog takes about 2.7 steps a second")
	for height in heights:
		assert_lt(height, 0.07, "the foot that sounds is on the ground")


func test_the_blade_is_in_front_of_him_while_it_strikes() -> void:
	var player := _stage.player
	var hub := player.diskos.light
	var nearest_to_front := {}
	var watch := func(_t: float) -> void:
		if player.diskos.attack.phase != Attack.Phase.SWING:
			return
		var at := player.global_transform.affine_inverse() * hub.global_position
		var blow := player.diskos.attack.blow.animation
		nearest_to_front[blow] = minf(nearest_to_front.get(blow, INF) as float, at.z)
	for tap in 3:
		_stage.hands.tap(&"strike")
		await _stage.run(0.33, watch)
	await _stage.run(0.4, watch)
	assert_eq(nearest_to_front.size(), 3)
	for blow: StringName in nearest_to_front:
		assert_lt(nearest_to_front[blow] as float, -0.85, blow)


func test_the_eyes_of_the_camera_are_above_his_shoulders() -> void:
	await _stage.run(0.6)
	var player := _stage.player
	var head := _bone_position("head").y
	var pivot := player.camera.camera.global_position.y
	assert_between(pivot, head - 0.15, head + 0.75)
