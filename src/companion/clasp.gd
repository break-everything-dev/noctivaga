class_name Clasp
extends Node
## Two hands that really meet: his left and her right.
##
## The animations only swing the arms; this brings both hands to one point between them, wherever
## the ground and their steps have put the shoulders.

const _FOLLOW_TIME := 0.09
const _SETTLING := 4

@export var naani: Naani

var _his_body: Skeleton3D
var _his: ArmReach
var _hers: ArmReach
## Where the hands meet, in his own space.
var _meeting := Vector3.INF
var _is_ready := false


func _process(delta: float) -> void:
	var him := naani.him()
	if him == null or not _prepare(him):
		return
	var is_holding := naani.states.is_in(&"Hand") and him.bond.companion == naani
	if not is_holding:
		_his.let_go()
		_hers.let_go()
		_meeting = Vector3.INF
		return
	# Smoothed as he sees it. Smoothed in the world, the hands would trail behind as they walk.
	var frame := him.get_global_transform_interpolated()
	var point := frame.affine_inverse() * _between()
	if not _meeting.is_finite() or _meeting.distance_to(point) > 1.0:
		_meeting = point
	_meeting = _meeting.lerp(point, 1.0 - exp(-delta / _FOLLOW_TIME))
	var clasped := _within_both_arms(frame * _meeting)
	var elbow := frame.basis.z + Vector3.DOWN * 0.2
	_his.reach(clasped, elbow)
	_hers.reach(clasped, elbow)


## Halfway between where the animations would have the two hands, so that they swing as one.
func _between() -> Vector3:
	var his_hand := _hand_of(_his_body, "hand_l")
	var her_hand := _hand_of(naani.animator.skeleton, "hand_r")
	return (his_hand + her_hand) * 0.5


## Her arm is shorter than his. Going back and forth between the two settles on a place that both
## can reach, instead of leaving a gap between their fingers.
func _within_both_arms(point: Vector3) -> Vector3:
	for _pass in _SETTLING:
		point = _his.nearest(_hers.nearest(point))
	return point


func _hand_of(skeleton: Skeleton3D, bone: String) -> Vector3:
	return (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	)


func _prepare(him: Player) -> bool:
	if _is_ready:
		return is_instance_valid(_his) and is_instance_valid(_hers)
	_is_ready = true
	var found := him.animator.model.find_children("*", "Skeleton3D", true, false)
	if not found.is_empty() and naani.animator.skeleton != null:
		_his_body = found[0]
		_his = ArmReach.attach(_his_body, "l")
		_hers = ArmReach.attach(naani.animator.skeleton, "r")
	return _his != null and _hers != null
