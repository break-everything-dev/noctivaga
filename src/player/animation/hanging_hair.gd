class_name HangingHair
extends SkeletonModifier3D
## Lets long loose hair hang down the back when a [HeadLook] turns the head, instead of swinging
## out with it like a pole. The clips know how the hair falls; only the turn that the look adds is
## taken back.

const _ROOTS := "cloak_hair_%d_1"
const _HEAD := &"head"
## The rest goes with the head, as hair does near the scalp.
const _STAYS := 0.88

var _before: Before
var _roots: Array[int] = []


## Remembers how the clip holds the head, before the look turns it.
class Before:
	extends SkeletonModifier3D
	var head := Basis.IDENTITY

	func _process_modification_with_delta(_delta: float) -> void:
		var skeleton := get_skeleton()
		head = skeleton.get_bone_global_pose(skeleton.find_bone(_HEAD)).basis


## Does nothing for somebody whose hair is short or tied.
static func attach(look: HeadLook) -> void:
	if not is_instance_valid(look) or look.get_skeleton() == null:
		return
	var skeleton := look.get_skeleton()
	var hair := HangingHair.new()
	while skeleton.find_bone(_ROOTS % hair._roots.size()) >= 0:
		hair._roots.append(skeleton.find_bone(_ROOTS % hair._roots.size()))
	if hair._roots.is_empty():
		hair.free()
		return
	hair._before = Before.new()
	skeleton.add_child(hair._before)
	skeleton.move_child(hair._before, look.get_index())
	skeleton.add_child(hair)
	skeleton.move_child(hair, look.get_index() + 1)


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	var head := skeleton.get_bone_global_pose(skeleton.find_bone(_HEAD)).basis.orthonormalized()
	var added := (head * _before.head.orthonormalized().inverse()).get_rotation_quaternion()
	var back := Quaternion.IDENTITY.slerp(added.inverse(), _STAYS)
	var here := head.get_rotation_quaternion()
	for bone in _roots:
		var local := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, here.inverse() * back * here * local)
