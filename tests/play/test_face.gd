extends GutTest
## Faces that blink, look, feel and speak.

const _MODEL := "res://assets/models/%s/%s.glb"
const _FACES: Array[String] = [
	"wanderer", "wanderer_plain", "naani", "mirdath", "monstruwacan", "youth"
]
## The bones that docs/ASSETS.md promises, each with a left and a right.
const _PAIRS: Array[String] = ["eyelid_", "lidlow_", "eye_", "mouth_", "cheek_", "brow_"]
const _SHUT := deg_to_rad(47.0)

var _skeleton: Skeleton3D
var _face: Face
## What the bones looked like after the last picture, clip and face together.
var _lid := 0.0
var _jaw := 0.0
var _eye := Vector2.ZERO


func test_who_has_a_face_and_who_has_none() -> void:
	for model in _FACES:
		assert_not_null(Face.attach(_body(model)), "%s has a face" % model)
	for model: String in ["watchman", "night_hound"]:
		assert_null(Face.attach(_body(model)), "%s has none" % model)


func test_every_face_has_all_its_bones_and_an_edge_for_light() -> void:
	for model in _FACES:
		var body := _body(model)
		var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var head := skeleton.find_bone(&"head")
		var bones: Array[String] = ["jaw"]
		for pair in _PAIRS:
			bones.append_array([pair + "l", pair + "r"])
		for title in bones:
			var bone := skeleton.find_bone(title)
			assert_ne(bone, -1, "%s has %s" % [model, title])
			assert_eq(skeleton.get_bone_parent(bone), head)
		for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			var material := mesh.get_active_material(0)
			assert_not_null(material.next_pass, "%s catches a light from behind" % model)


func test_a_scene_finds_the_face_of_somebody_on_stage() -> void:
	var who := Extra.new()
	who.model_name = &"mirdath"
	who.rests = &"idle_hum"
	add_child_autofree(who)
	assert_not_null(Face.of(who))


func test_the_eyes_blink_and_open_again() -> void:
	_stage("naani")
	var most := 0.0
	for picture in 60 * 7:
		await get_tree().process_frame
		most = maxf(most, _lid)
	assert_gt(most, 0.9, "shut for a moment in seven seconds")
	_face.blink()
	await wait_seconds(0.4)
	assert_lt(_lid, 0.3, "and open after a blink")


func test_who_sleeps_does_not_blink() -> void:
	_stage("naani", &"lie")
	await wait_seconds(0.3)
	_face.blink()
	var least := 1.0
	for picture in 30:
		await get_tree().process_frame
		least = minf(least, _lid)
	assert_gt(least, 0.95)


func test_the_eyes_follow_but_not_round_the_corner() -> void:
	_stage("naani")
	var thing := Node3D.new()
	add_child_autofree(thing)
	_face.watch(thing)
	thing.position = _face.eyes() + Vector3(1.0, 0.0, 3.0)
	await wait_seconds(0.5)
	assert_between(rad_to_deg(_eye.x), 8.0, 30.0, "a little to her left")
	thing.position = _face.eyes() + Vector3(3.0, 0.0, 2.6)
	await wait_seconds(0.5)
	assert_lt(rad_to_deg(_eye.length()), 25.5, "as far as eyes go")
	thing.position = _face.eyes() + Vector3(0.5, 0.0, -3.0)
	await wait_seconds(0.5)
	assert_lt(rad_to_deg(_eye.length()), 25.5, "behind her")


func test_only_his_own_spoken_lines_move_the_mouth() -> void:
	_stage("naani")
	Events.speech_started.emit({"id": &"after_fight_01", "speaker": "wanderer"})
	assert_false(_face.is_speaking(), "somebody else speaks")
	var thought := {"id": &"after_fight_01", "speaker": "naani", "channel": "aether"}
	Events.speech_started.emit(thought)
	assert_false(_face.is_speaking(), "she only thinks it")
	Events.speech_started.emit({"id": &"after_fight_01", "speaker": "naani", "channel": "spoken"})
	assert_true(_face.is_speaking())
	var most := 0.0
	for picture in 60:
		await get_tree().process_frame
		most = maxf(most, _jaw)
	assert_between(rad_to_deg(most), 1.0, 6.0, "a few degrees")
	Events.speech_finished.emit(&"after_fight_01")
	await wait_seconds(0.8)
	assert_false(_face.is_speaking())
	assert_lt(rad_to_deg(_jaw), 0.2, "the mouth is shut again")


func test_a_smile_and_a_worry_come_and_go_by_themselves() -> void:
	_stage("naani")
	_face.worry_to(1.0, 0.1)
	await wait_seconds(0.2)
	_face.worry_to(0.0, 0.2)
	_face.smile_to(1.0, 0.2)
	await wait_seconds(0.4)
	assert_almost_eq(_face.smile, 1.0, 0.01)
	assert_almost_eq(_face.worry, 0.0, 0.01)


func test_long_hair_hangs_when_the_head_turns() -> void:
	_stage("mirdath", &"idle_hum")
	var look := HeadLook.new()
	look.bone_name = "head"
	_skeleton.add_child(look)
	var seen: Dictionary[StringName, Quaternion] = {}
	_skeleton.skeleton_updated.connect(
		func() -> void:
			for title: StringName in [&"head", &"cloak_hair_2_1"]:
				var pose := _skeleton.get_bone_global_pose(_skeleton.find_bone(title))
				seen[title] = pose.basis.get_rotation_quaternion()
	)
	await wait_seconds(0.2)
	var before := seen.duplicate()
	var thing := Node3D.new()
	add_child_autofree(thing)
	thing.position = _face.eyes() + Vector3(3.0, 0.0, 1.2)
	look.follow(thing)
	await wait_seconds(1.2)
	var head := rad_to_deg(before[&"head"].angle_to(seen[&"head"]))
	var hair := rad_to_deg(before[&"cloak_hair_2_1"].angle_to(seen[&"cloak_hair_2_1"]))
	assert_gt(head, 35.0, "her head has turned")
	assert_lt(hair, 20.0, "her hair has not")


func test_a_voice_is_loud_and_then_over() -> void:
	var stream := SoundBank.load_stream(Speech.VOICE_FOLDER + "/after_fight_01.ogg", false)
	var voice := VoiceLevel.new(stream)
	var most := 0.0
	for picture in ceili(stream.get_length() * 60.0) + 30:
		voice.advance(1.0 / 60.0)
		most = maxf(most, voice.loudness)
	assert_gt(most, 0.5)
	assert_eq(voice.loudness, 0.0, "silent after the end")


func _body(model: String) -> Node3D:
	var body: Node3D = (load(_MODEL % [model, model]) as PackedScene).instantiate()
	add_child_autofree(body)
	return body


func _stage(model: String, clip: StringName = &"idle") -> void:
	var body := _body(model)
	var clips := body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	clips.play(clip)
	_face = Face.attach(body)
	_skeleton = _face.get_skeleton()
	_face.modification_processed.connect(_look_at_the_result)


func _look_at_the_result() -> void:
	_lid = _turned(&"eyelid_l").x / _SHUT
	_jaw = _turned(&"jaw").x
	var eye := _turned(&"eye_l")
	_eye = Vector2(eye.y, eye.x)


func _turned(title: StringName) -> Vector3:
	var bone := _skeleton.find_bone(title)
	if bone < 0:
		return Vector3.ZERO
	var rest := _skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
	return (rest.inverse() * _skeleton.get_bone_pose_rotation(bone)).get_euler()
