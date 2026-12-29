class_name Face
extends SkeletonModifier3D
## A living face: it blinks, looks, smiles, worries, and moves its mouth when it speaks.
##
## Works on top of whatever clip is playing. Bodies come alive by themselves, because those who put
## a body on stage call [method attach]; a scene only says what is felt:
## [codeblock]
## var face := Face.of(naani)
## face.watch(player)          # eyes meet eyes; null lets them wander again
## face.smile_to(1.0, 1.2)     # or set face.smile directly
## [/codeblock]
## The bones and their ranges are described in docs/ASSETS.md. A body without some of them simply
## does less.

## Whose lines move the mouth of which model. Naani and Mirdath are one woman.
const _VOICES: Dictionary[String, Array] = {
	"wanderer": [&"wanderer"],
	"wanderer_plain": [&"wanderer"],
	"naani": [&"naani", &"mirdath"],
	"mirdath": [&"mirdath", &"naani"],
	"monstruwacan": [&"monstruwacan"],
	"youth": [&"youth"],
}
## Speech that is only thought, read or sent moves no lips.
const _SPOKEN := "spoken"
const _HEAD := &"head"

const _LID_SHUT := deg_to_rad(47.0)
## Clips have blinks of their own. While one has the lids lower than this, no other begins.
const _LID_BUSY := 0.3
const _BLINK_EVERY := Vector2(3.0, 6.0)
const _BLINK_CLOSE := 0.07
const _BLINK_OPEN := 0.14

const _EYE_LIMIT := deg_to_rad(25.0)
## Further to the side than this the eyes do not even try.
const _GIVE_UP := deg_to_rad(65.0)
const _EYE_SPEED := 28.0
const _DART_EVERY := Vector2(0.7, 2.6)
const _DART_WATCHING := deg_to_rad(1.1)
const _DART_WANDERING := deg_to_rad(5.0)
## The upper lid goes down with a lowered gaze.
const _LID_FOLLOWS := 0.55

const _ATTACK := 0.04
const _RELEASE := 0.09
const _JAW_SPEAKING := deg_to_rad(4.5)

# How far each bone goes, in metres and radians, for the left side. X is out, Y up, Z forward.
const _SMILE_CORNER := Vector3(0.0068, 0.0070, -0.0048)
const _SMILE_CHEEK := Vector3(0.0018, 0.0062, 0.0036)
const _SMILE_LOW_LID := deg_to_rad(11.0)
const _SMILE_LID := 0.10
const _SMILE_BROW := Vector3(0.0003, 0.0008, 0.0)
const _SMILE_JAW := deg_to_rad(0.5)
const _WORRY_CORNER := Vector3(-0.0012, -0.0024, 0.0004)
const _WORRY_BROW := Vector3(-0.0016, 0.0034, 0.0004)
const _WORRY_LOW_LID := deg_to_rad(4.0)
const _ROUND_CORNER := Vector3(-0.0022, 0.0, 0.0012)
const _WIDE_CORNER := Vector3(0.0010, 0.0, -0.0006)

## 0 calm, 1 joy.
@export_range(0.0, 1.0) var smile := 0.0
## 0 calm, 1 afraid for somebody.
@export_range(0.0, 1.0) var worry := 0.0
## The speakers (see docs/ARCHITECTURE.md, section 7) whose lines this mouth says.
@export var speaks_as: Array[StringName] = []

var _bones: Dictionary[StringName, int] = {}
var _dice := RandomNumberGenerator.new()
var _target: Node3D
var _gaze := Vector2.ZERO
var _dart := Vector2.ZERO
var _dart_in := 0.0
var _blink_in := 0.0
var _blink := -1.0
var _voice: VoiceLevel
var _line: StringName = &""
var _open := 0.0
var _round := 0.0
var _feelings: Dictionary[NodePath, Tween] = {}


## Gives a body a living face and returns it, or null if it has none to move. [param body] is an
## instance of a model from [code]assets/models[/code].
static func attach(body: Node) -> Face:
	for node in body.find_children("*", "Skeleton3D", true, false):
		var skeleton := node as Skeleton3D
		if skeleton.find_bone(&"eyelid_l") < 0:
			continue
		var face := Face.new()
		face.name = "Face"
		var model := body.scene_file_path.get_file().get_basename()
		face.speaks_as.assign(_VOICES.get(model, []) as Array)
		face._dice.seed = hash(model)
		skeleton.add_child(face)
		return face
	return null


## The face of somebody on stage, or null.
static func of(somebody: Node) -> Face:
	for skeleton in somebody.find_children("*", "Skeleton3D", true, false):
		for child in skeleton.get_children():
			if child is Face and not child.is_queued_for_deletion():
				return child
	return null


func _ready() -> void:
	var skeleton := get_skeleton()
	for bone in skeleton.get_bone_count():
		_bones[StringName(skeleton.get_bone_name(bone))] = bone
	_blink_in = _dice.randf_range(0.5, _BLINK_EVERY.y)
	Events.speech_started.connect(_on_speech_started)
	Events.speech_finished.connect(_on_speech_finished)


## The eyes follow somebody, or something such as the camera. If it has a face, they meet its
## eyes. Null lets them wander.
func watch(target: Node3D) -> void:
	_target = target
	_dart_in = 0.0


## Smiles, or stops smiling, over some seconds.
func smile_to(amount: float, seconds: float = 0.8) -> void:
	_feel(^"smile", amount, seconds)


func worry_to(amount: float, seconds: float = 0.8) -> void:
	_feel(^"worry", amount, seconds)


func blink() -> void:
	_blink = 0.0


## Between the eyes, in the world.
func eyes() -> Vector3:
	var skeleton := get_skeleton()
	var between := (_centre(skeleton, &"eyelid_l") + _centre(skeleton, &"eyelid_r")) * 0.5
	return skeleton.global_transform * between


func is_speaking() -> bool:
	return _voice != null


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _bones.is_empty():
		return
	_listen(delta)
	_aim(skeleton, delta)
	_pose_eyes(skeleton, delta)
	_pose_mouth(skeleton)


# --- Speaking ---


func _on_speech_started(line: Dictionary) -> void:
	if line.get("channel", _SPOKEN) != _SPOKEN:
		return
	if not speaks_as.has(StringName(line.get("speaker", "") as String)):
		return
	_line = line["id"]
	var stream := SoundBank.load_stream("%s/%s.ogg" % [Speech.VOICE_FOLDER, _line], false)
	_voice = VoiceLevel.new(stream) if stream != null else null


func _on_speech_finished(id: StringName) -> void:
	if id == _line:
		_voice = null


func _listen(delta: float) -> void:
	var wanted := 0.0
	var rounded := 0.0
	if _voice != null:
		_voice.advance(delta)
		# A hiss is loud with the teeth together.
		wanted = _voice.loudness * (1.0 - 0.7 * _voice.sharpness)
		rounded = _voice.loudness * (0.5 - _voice.sharpness) * 2.0
	elif _open < 0.001:
		_open = 0.0
		_round = 0.0
		return
	var time := _ATTACK if wanted > _open else _RELEASE
	_open = lerpf(_open, wanted, 1.0 - exp(-delta / time))
	_round = lerpf(_round, rounded, 1.0 - exp(-delta / _RELEASE))


# --- Looking ---


func _aim(skeleton: Skeleton3D, delta: float) -> void:
	_dart_in -= delta
	if _dart_in <= 0.0:
		_dart_in = _dice.randf_range(_DART_EVERY.x, _DART_EVERY.y)
		var far := _DART_WATCHING if is_instance_valid(_target) else _DART_WANDERING
		_dart = Vector2(_dice.randfn(0.0, far), _dice.randfn(0.0, far * 0.4))
	var wanted := _dart
	if is_instance_valid(_target) and _target.is_inside_tree():
		var way := _angles_to(skeleton, _seen_point())
		if absf(way.x) < _GIVE_UP and absf(way.y) < _GIVE_UP:
			wanted += way
	wanted = wanted.limit_length(_EYE_LIMIT)
	_gaze = _gaze.lerp(wanted, 1.0 - exp(-delta * _EYE_SPEED))


func _seen_point() -> Vector3:
	var other := of(_target)
	return other.eyes() if other != null else _target.global_position


## Yaw (to the left) and pitch (down) from straight ahead to a point in the world.
func _angles_to(skeleton: Skeleton3D, point: Vector3) -> Vector2:
	var head := skeleton.get_bone_global_pose(_bones[_HEAD]).basis
	var straight := head * skeleton.get_bone_global_rest(_bones[_HEAD]).basis.inverse()
	var between := (_centre(skeleton, &"eyelid_l") + _centre(skeleton, &"eyelid_r")) * 0.5
	var way := straight.inverse() * (skeleton.global_transform.affine_inverse() * point - between)
	return Vector2(atan2(way.x, way.z), -atan2(way.y, Vector2(way.x, way.z).length()))


func _centre(skeleton: Skeleton3D, bone: StringName) -> Vector3:
	return skeleton.get_bone_global_pose(_bones[bone]).origin


func _pose_eyes(skeleton: Skeleton3D, delta: float) -> void:
	var asleep := _lid_of_clip(skeleton)
	var shut := maxf(asleep, _blinked(asleep, delta))
	shut = maxf(shut, clampf(_gaze.y * _LID_FOLLOWS / _LID_SHUT, -0.15, 0.5) + smile * _SMILE_LID)
	var turn := Quaternion.from_euler(Vector3(_gaze.y, _gaze.x, 0.0))
	var low := -(smile * _SMILE_LOW_LID + worry * _WORRY_LOW_LID) * (1.0 - asleep)
	for side: String in ["l", "r"]:
		_turn(skeleton, "eyelid_" + side, Quaternion(Vector3.RIGHT, shut * _LID_SHUT))
		_turn(skeleton, "lidlow_" + side, Quaternion(Vector3.RIGHT, low))
		_turn(skeleton, "eye_" + side, turn)


## How far the clip has shut the eyes, 0 to 1.
func _lid_of_clip(skeleton: Skeleton3D) -> float:
	var bone := _bones[&"eyelid_l"]
	var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
	var turned := rest.inverse() * skeleton.get_bone_pose_rotation(bone)
	return clampf(2.0 * atan2(turned.x, turned.w) / _LID_SHUT, 0.0, 1.0)


func _blinked(asleep: float, delta: float) -> float:
	if _blink < 0.0:
		_blink_in -= delta
		if _blink_in > 0.0:
			return 0.0
		if asleep > _LID_BUSY:
			_blink_in = _BLINK_EVERY.x
			return 0.0
		_blink = 0.0
	_blink += delta
	if _blink >= _BLINK_CLOSE + _BLINK_OPEN:
		_blink = -1.0
		_blink_in = _dice.randf_range(_BLINK_EVERY.x, _BLINK_EVERY.y)
		return 0.0
	if _blink < _BLINK_CLOSE:
		return smoothstep(0.0, _BLINK_CLOSE, _blink)
	return 1.0 - smoothstep(_BLINK_CLOSE, _BLINK_CLOSE + _BLINK_OPEN, _blink)


# --- Mouth, cheeks and brows ---


func _pose_mouth(skeleton: Skeleton3D) -> void:
	var jaw := _open * _JAW_SPEAKING + smile * _SMILE_JAW
	_turn(skeleton, "jaw", Quaternion(Vector3.RIGHT, jaw))
	var corner := _SMILE_CORNER * smile + _WORRY_CORNER * worry
	corner += _ROUND_CORNER * maxf(_round, 0.0) + _WIDE_CORNER * maxf(-_round, 0.0)
	var cheek := _SMILE_CHEEK * smile
	var brow := _WORRY_BROW * worry + _SMILE_BROW * smile
	for side: String in ["l", "r"]:
		var mirror := Vector3(1.0 if side == "l" else -1.0, 1.0, 1.0)
		_shift(skeleton, "mouth_" + side, corner * mirror)
		_shift(skeleton, "cheek_" + side, cheek * mirror)
		_shift(skeleton, "brow_" + side, brow * mirror)


## Turns a bone away from its rest, about the axes of the body.
func _turn(skeleton: Skeleton3D, title: StringName, by: Quaternion) -> void:
	var bone: int = _bones.get(title, -1)
	if bone >= 0:
		var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(bone, rest * by)


## Moves a bone away from its rest, along the axes of the body.
func _shift(skeleton: Skeleton3D, title: StringName, by: Vector3) -> void:
	var bone: int = _bones.get(title, -1)
	if bone >= 0:
		var rest := skeleton.get_bone_rest(bone)
		skeleton.set_bone_pose_position(bone, rest * by)


func _feel(what: NodePath, amount: float, seconds: float) -> void:
	if _feelings.has(what):
		_feelings[what].kill()
	var change := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	change.tween_property(self, what, amount, seconds)
	_feelings[what] = change
