extends GutTest
## The bent arm against the real Wanderer: does the palm arrive, and does the arm stay an arm?

const WANDERER := "res://assets/models/wanderer/wanderer.glb"
const ELBOW := Vector3(0, -0.2, -1)

var _skeleton: Skeleton3D
var _arm: ArmReach
## Bone positions as drawn, after the arm has been bent.
var _drawn: Dictionary[String, Vector3] = {}


func before_each() -> void:
	var body: Node3D = (load(WANDERER) as PackedScene).instantiate()
	add_child_autofree(body)
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	_arm = ArmReach.attach(_skeleton, "l")
	_arm.modification_processed.connect(_note_bones)


func _note_bones() -> void:
	for bone: String in ["upperarm_l", "lowerarm_l", "wrist_l", "hand_l"]:
		var pose := _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))
		_drawn[bone] = _skeleton.global_transform * pose.origin


func _reach(point: Vector3) -> void:
	for frame in 60:
		_arm.reach(point, ELBOW)
		await get_tree().process_frame


func test_the_arm_ends_at_the_wrist_and_the_palm_is_beyond() -> void:
	var wrist := _skeleton.find_bone("wrist_l")
	assert_eq(_arm.get_end_bone(0), wrist)
	assert_eq(_skeleton.get_bone_parent(wrist), _skeleton.find_bone("lowerarm_l"))
	var lower := _skeleton.get_bone_rest(_skeleton.find_bone("lowerarm_l")).origin.length()
	var hand := _skeleton.get_bone_rest(wrist).origin.length()
	assert_almost_eq(_arm._length, lower + hand, 0.001)
	assert_between(_arm._length, 0.45, 0.65, "metres, a man's arm")


func test_the_palm_arrives() -> void:
	for point: Vector3 in [Vector3(0.42, 0.95, 0.05), Vector3(0.5, 1.05, 0.2)]:
		await _reach(point)
		var miss := _drawn["hand_l"].distance_to(point)
		gut.p("palm misses %s by %.3f m" % [point, miss])
		assert_lt(miss, 0.01)
		var upper := _drawn["upperarm_l"].distance_to(_drawn["lowerarm_l"])
		var fore := _drawn["lowerarm_l"].distance_to(_drawn["wrist_l"])
		assert_almost_eq(upper + fore, _arm._length, 0.01, "nothing is stretched")


func test_it_gives_up_on_what_is_too_far() -> void:
	await _reach(Vector3(2.5, 1.0, 0.0))
	assert_eq(_arm.influence, 0.0)
