class_name FootPlants
extends RefCounted
## Notices when a foot of the drawn body comes down, so that steps are heard when they are seen.

enum Foot { NONE, LEFT, RIGHT }

const _BONES: Array[String] = ["ball_l", "ball_r"]
## A foot has to rise this far, in metres, before it can come down again.
const _LIFT := 0.035
## Height above its lowest point at which it counts as down.
const _DOWN := 0.018
## How fast the remembered lowest point follows a changed gait, in m/s.
const _FORGET := 0.05

var _skeleton: Skeleton3D
var _indices := PackedInt32Array()
var _lowest := PackedFloat32Array([INF, INF])
var _is_up := [false, false]


## Returns false if the skeleton has no feet by these names.
func setup(skeleton: Skeleton3D) -> bool:
	_skeleton = skeleton
	for bone in _BONES:
		_indices.append(skeleton.find_bone(bone))
	return -1 not in _indices


## The foot that came down since the last call.
func update(delta: float) -> Foot:
	var planted := Foot.NONE
	for side in _indices.size():
		var height := _skeleton.get_bone_global_pose(_indices[side]).origin.y
		_lowest[side] = minf(_lowest[side] + _FORGET * delta, height)
		if height > _lowest[side] + _LIFT:
			_is_up[side] = true
		elif _is_up[side] and height < _lowest[side] + _DOWN:
			_is_up[side] = false
			planted = Foot.LEFT if side == 0 else Foot.RIGHT
	return planted
