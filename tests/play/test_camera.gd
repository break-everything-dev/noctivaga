extends GutTest
## The camera: where it stays, how it breathes, and that walls never make it jump.

var _stage: TestStage
var _rig: CameraRig


func before_each() -> void:
	_stage = TestStage.new()
	add_child_autofree(_stage)
	_rig = _stage.player.camera
	await _stage.run(0.5)


func _distance() -> float:
	var pivot := _stage.player.global_position + Vector3.UP * 1.55
	return _rig.camera.global_position.distance_to(pivot)


func test_breathes_out_when_sprinting() -> void:
	var still := _distance()
	assert_almost_eq(still, 3.43, 0.1)
	_stage.hands.hold(&"move_forward")
	_stage.hands.hold(&"sprint")
	await _stage.run(2.5)
	assert_between(_distance(), 4.9, 5.7)


func test_comes_closer_to_listen() -> void:
	_stage.hands.hold(&"listen")
	await _stage.run(1.5)
	assert_lt(_distance(), 2.4)


func test_never_stands_behind_a_wall() -> void:
	_stage.add_child(TestStage.block(Vector3(8, 4, 0.4), Vector3(0, 2, 2.0)))
	await _stage.run(0.3)
	assert_lt(_rig.camera.global_position.z, 1.8)


func test_glides_past_a_pillar() -> void:
	_stage.add_child(TestStage.block(Vector3(0.6, 5, 0.6), Vector3(4, 2.5, 2.2)))
	var last := [_distance()]
	var biggest := [0.0]
	var watch := func(_t: float) -> void:
		var now := _distance()
		biggest[0] = maxf(biggest[0] as float, absf(now - (last[0] as float)))
		last[0] = now
	_stage.hands.hold(&"move_right")
	await _stage.run(2.2, watch)
	assert_lt(biggest[0] as float, 0.45, "no more than this between two frames")


func test_the_look_stick_turns_the_view_and_the_way_he_goes() -> void:
	_stage.hands.hold(&"look_right")
	await _stage.run(0.5)
	_stage.hands.release(&"look_right")
	var turned := rad_to_deg(_rig.yaw())
	assert_between(turned, -90.0, -50.0)
	_stage.hands.hold(&"move_forward")
	await _stage.run(0.8)
	assert_almost_eq(rad_to_deg(_stage.player.rotation.y), turned, 3.0)


func test_frames_a_landmark_and_reports_it() -> void:
	var landmark := Landmark.new()
	landmark.id = &"test_tower"
	landmark.position = Vector3(60, 30, 20)
	_stage.add_child(landmark)
	watch_signals(Events)
	_stage.hands.hold(&"frame")
	await _stage.run(3.0)
	var offset := landmark.global_position - _rig.camera.global_position
	assert_lt(rad_to_deg(_rig.aim().angle_to(offset)), 4.0)
	assert_signal_emitted_with_parameters(Events, "landmark_seen", [&"test_tower"])


func test_brings_a_hunter_into_view_but_yields_to_the_hand() -> void:
	var hunter := Node3D.new()
	hunter.position = Vector3(8, 0, 1)
	_stage.add_child(hunter)
	Events.awareness_changed.emit(hunter, Senses.Awareness.HUNTING)
	await _stage.run(2.0)
	var offset := hunter.global_position - _stage.player.global_position
	var angle := rad_to_deg(_rig.forward().angle_to(offset * Vector3(1, 0, 1)))
	assert_lt(angle, 42.0)
	assert_gt(angle, 20.0, "it is brought into the picture, not into the middle")


func test_comfort_settings_silence_the_camera() -> void:
	Settings.set_value(&"comfort.camera_sway", 0.0)
	Settings.set_value(&"comfort.camera_shake", 0.0)
	await _stage.run(0.1)
	var before := _rig.camera.global_basis
	Events.camera_shaken.emit(1.0, _stage.player.global_position)
	await _stage.run(0.2)
	assert_true(before.is_equal_approx(_rig.camera.global_basis))
	Settings.reset()
