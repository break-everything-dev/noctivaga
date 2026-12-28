class_name CreatureLook
extends LookAtModifier3D
## Turns a creature's head towards what holds its interest, within what its neck can do.

const _EASE := 2.2

var _is_wanted := false


func _ready() -> void:
	duration = 0.4
	use_angle_limitation = true
	symmetry_limitation = true
	primary_limit_angle = deg_to_rad(120.0)
	secondary_limit_angle = deg_to_rad(70.0)
	influence = 0.0


## Finds out from the rest pose which way this skull looks: rigs do not agree about it.
func fit(skeleton: Skeleton3D, bone: int) -> void:
	bone_name = skeleton.get_bone_name(bone)
	var rest := skeleton.get_bone_global_rest(bone).basis.orthonormalized()
	var best_forward := 0.0
	var best_up := 0.0
	for axis in 3:
		var ahead := rest[axis].dot(Vector3.BACK)
		if absf(ahead) > absf(best_forward):
			best_forward = ahead
			# The enum lists +X, -X, +Y, -Y, +Z, -Z.
			forward_axis = (axis * 2 + (0 if ahead > 0.0 else 1)) as SkeletonModifier3D.BoneAxis
		if absf(rest[axis].dot(Vector3.UP)) > best_up:
			best_up = absf(rest[axis].dot(Vector3.UP))
			primary_rotation_axis = axis as Vector3.Axis


func follow(target: Node3D) -> void:
	_is_wanted = target != null
	if target != null:
		target_node = get_path_to(target)


func _process(delta: float) -> void:
	influence = move_toward(influence, 0.85 if _is_wanted else 0.0, _EASE * delta)
