class_name Stoop
extends SkeletonModifier3D
## Bends somebody forward from the hips, on top of whatever he is doing.

const _SPINE: Array[StringName] = [&"spine_01", &"spine_02", &"spine_top"]

var _each := 0.0


## Bends [param who] by so many degrees, or returns null if he has no spine to bend.
static func attach(who: Node3D, degrees: float) -> Stoop:
	var found := who.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return null
	var stoop := Stoop.new()
	stoop._each = deg_to_rad(degrees) / _SPINE.size()
	var skeleton := found[0] as Skeleton3D
	skeleton.add_child(stoop)
	# Before all others: heads and hands start from where the back has gone.
	skeleton.move_child(stoop, 0)
	return stoop


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	for title in _SPINE:
		var bone := skeleton.find_bone(title)
		if bone < 0:
			continue
		var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis
		var forward := Basis(Vector3.RIGHT, _each)
		var turn := above.inverse() * forward * above
		var pose := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, turn.get_rotation_quaternion() * pose)
