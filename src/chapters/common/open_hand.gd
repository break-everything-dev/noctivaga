class_name OpenHand
extends SkeletonModifier3D
## Lays an open hand on something, instead of only bringing it there: says where its fingers point
## and which way its palm looks. An [ArmReach] on the same arm does the rest.

## How far the fingers bend round what they lie on, joint by joint, in radians.
const _BEND := 0.22
const _FINGERS: Array[String] = ["index", "middle", "ring", "pinky"]

var _wrist := -1
var _joints := PackedInt32Array()
var _mirror := 1.0
var _fingers := Vector3.UP
var _palm := Vector3.FORWARD


## [param arm] is what carries the hand on [param side], [code]l[/code] or [code]r[/code].
static func attach(arm: ArmReach, side: String) -> OpenHand:
	var skeleton := arm.get_skeleton()
	var hand := OpenHand.new()
	hand._wrist = skeleton.find_bone("wrist_%s" % side)
	hand._mirror = 1.0 if side == "l" else -1.0
	for finger in _FINGERS:
		for joint: String in ["01", "02", "03"]:
			hand._joints.append(skeleton.find_bone("%s_%s_%s" % [finger, joint, side]))
	skeleton.add_child(hand)
	# The palm is somewhere else once the hand has turned.
	hand.modification_processed.connect(arm.note_palm)
	return hand


## Both are directions in the world. Call every frame while what it lies on moves.
func lie(fingers: Vector3, palm: Vector3) -> void:
	_fingers = fingers
	_palm = palm


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	var to_body := skeleton.global_basis.orthonormalized().inverse()
	var along := (to_body * _fingers).normalized()
	# Along the wrist lie the fingers, and across it, mirrored on the right, looks the palm.
	var across := (to_body * _palm).slide(along).normalized() * _mirror
	var wanted := Basis(across, along, across.cross(along))
	var arm := skeleton.get_bone_global_pose(skeleton.get_bone_parent(_wrist)).basis
	var turn := (arm.orthonormalized().inverse() * wanted).get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(_wrist, turn)
	for joint in _joints:
		if joint >= 0:
			var straight := skeleton.get_bone_rest(joint).basis.get_rotation_quaternion()
			var bent := straight * Quaternion(Vector3.RIGHT, _BEND)
			skeleton.set_bone_pose_rotation(joint, bent)
