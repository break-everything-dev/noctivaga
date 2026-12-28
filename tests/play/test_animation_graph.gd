extends GutTest
## The blend tree, tried on a skeleton of three bones whose pose says which clip is playing.

const ANGLES: Dictionary[StringName, float] = {
	&"idle": 0.0,
	&"walk": 0.2,
	&"jog": 0.4,
	&"sprint": 0.6,
	&"crouch_idle": -0.2,
	&"strike_1": 1.0,
	&"strike_2": 1.4,
	&"spin_hold": -1.0,
	&"sit": 0.8,
}

var _graph: PlayerAnimationGraph
var _skeleton: Skeleton3D


func before_each() -> void:
	var body := Node3D.new()
	add_child_autofree(body)
	_skeleton = Skeleton3D.new()
	_skeleton.name = "Skeleton3D"
	body.add_child(_skeleton)
	for bone: String in ["hips", "spine_top", "head"]:
		var index := _skeleton.add_bone(bone)
		if index > 0:
			_skeleton.set_bone_parent(index, index - 1)
	var clips := AnimationPlayer.new()
	body.add_child(clips)
	var library := AnimationLibrary.new()
	for clip in ANGLES:
		library.add_animation(clip, _pose(ANGLES[clip], not String(clip).begins_with("strike")))
	clips.add_animation_library(&"", library)
	_graph = PlayerAnimationGraph.new()
	body.add_child(_graph)
	_graph.setup(clips, _skeleton, PlayerTuning.new())


## Every bone turned by one angle for half a second.
func _pose(angle: float, looping: bool) -> Animation:
	var clip := Animation.new()
	clip.length = 0.5
	clip.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
	for bone: String in ["hips", "spine_top", "head"]:
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("Skeleton3D:%s" % bone))
		clip.rotation_track_insert_key(track, 0.0, Quaternion(Vector3.RIGHT, angle))
	return clip


func _run(seconds: float) -> void:
	for frame in roundi(seconds * 60.0):
		await get_tree().process_frame
		_graph.update(1.0 / 60.0)


func _angle(bone: String) -> float:
	var turn := _skeleton.get_bone_pose_rotation(_skeleton.find_bone(bone))
	return turn.get_euler().x


func test_gaits_blend_by_speed() -> void:
	_graph.set_motion(&"stand", Vector3.ZERO)
	await _run(0.3)
	assert_almost_eq(_angle("hips"), 0.0, 0.02)
	_graph.set_motion(&"stand", Vector3(0, 0, -4.2))
	await _run(0.5)
	assert_almost_eq(_angle("hips"), 0.4, 0.02)
	_graph.set_motion(&"stand", Vector3(0, 0, -5.1))
	await _run(0.5)
	assert_almost_eq(_angle("hips"), 0.5, 0.03, "halfway between a jog and a sprint")


func test_a_sharp_turn_never_shows_him_standing() -> void:
	_graph.set_motion(&"stand", Vector3(0, 0, -4.2))
	await _run(0.5)
	var lowest := INF
	for speed: float in [2.0, 0.2, 0.0, 0.2, 2.0, 4.2]:
		_graph.set_motion(&"stand", Vector3(0, 0, -speed))
		await _run(0.0167)
		lowest = minf(lowest, _angle("hips"))
	assert_gt(lowest, 0.15, "the legs keep going")


func test_a_missing_clip_falls_back() -> void:
	_graph.set_motion(&"hand", Vector3(0, 0, -2.2))
	await _run(0.5)
	assert_almost_eq(_angle("hips"), 0.2, 0.02, "walks where hand_walk is missing")
	_graph.set_motion(&"crouch", Vector3.ZERO)
	await _run(0.5)
	assert_almost_eq(_angle("hips"), -0.2, 0.02)


func test_an_action_covers_the_gait_and_leaves() -> void:
	_graph.set_motion(&"stand", Vector3(0, 0, -4.2))
	_graph.play(&"strike_1", 0.6)
	await _run(0.3)
	assert_almost_eq(_angle("hips"), 1.0, 0.05)
	_graph.play(&"strike_2", 0.6)
	await _run(0.3)
	assert_almost_eq(_angle("hips"), 1.4, 0.05, "the next blow takes over")
	await _run(0.6)
	assert_almost_eq(_angle("hips"), 0.4, 0.02, "and the run comes back by itself")


func test_a_looping_action_stays_until_it_is_stopped() -> void:
	_graph.play(&"sit", 0.0)
	await _run(2.0)
	assert_almost_eq(_angle("hips"), 0.8, 0.02)
	_graph.stop()
	await _run(0.4)
	assert_almost_eq(_angle("hips"), 0.0, 0.02)


func test_the_spin_only_moves_the_upper_body() -> void:
	_graph.set_motion(&"stand", Vector3(0, 0, -2.2))
	_graph.set_upper(true)
	await _run(0.5)
	assert_almost_eq(_angle("hips"), 0.2, 0.02)
	assert_almost_eq(_angle("spine_top"), -1.0, 0.03)


func test_feet_are_heard_when_they_come_down() -> void:
	for side: String in ["ball_l", "ball_r"]:
		_skeleton.add_bone(side)
	var feet := FootPlants.new()
	assert_true(feet.setup(_skeleton))
	var steps: Array[FootPlants.Foot] = []
	for frame in 121:
		var phase := frame / 60.0 * TAU
		for side in 2:
			var height := maxf(sin(phase + PI * side), 0.0) * 0.12
			_skeleton.set_bone_pose_position(3 + side, Vector3(0, 0.03 + height, 0))
		var foot := feet.update(1.0 / 60.0)
		if foot != FootPlants.Foot.NONE:
			steps.append(foot)
	var left := FootPlants.Foot.LEFT
	var right := FootPlants.Foot.RIGHT
	assert_eq(steps, [left, right, left, right] as Array[FootPlants.Foot])
