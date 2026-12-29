class_name Eyelids
extends SkeletonModifier3D
## Closes and opens somebody's eyes for a scene, whatever clip he is playing. Add it to his
## skeleton.

const _BONES: Array[StringName] = [&"eyelid_l", &"eyelid_r"]
const _SHUT := deg_to_rad(47.0)

## 0 open, 1 shut.
@export_range(0.0, 1.0) var shut := 1.0


## The eyelids of a figure, or null if it has none.
static func of(figure: Node3D) -> Eyelids:
	for skeleton: Skeleton3D in figure.find_children("*", "Skeleton3D", true, false):
		if skeleton.find_bone(_BONES[0]) >= 0:
			var lids := Eyelids.new()
			skeleton.add_child(lids)
			return lids
	return null


## Opens them the way one does who has been dreaming: a little, shut again, and then at last.
func open_slowly() -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "shut", 0.72, 0.5)
	tween.tween_property(self, "shut", 1.0, 0.35)
	tween.tween_property(self, "shut", 0.0, 0.9).set_delay(0.25)


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	for title in _BONES:
		var bone := skeleton.find_bone(title)
		var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(bone, rest * Quaternion(Vector3.RIGHT, _SHUT * shut))
