class_name ArmReach
extends TwoBoneIK3D
## Bends one arm so that the hand arrives at a point, on top of whatever the animation does.
##
## It is given a point and eases in and out by itself. Beyond what the arm can reach it gives up
## gracefully instead of stretching.

const _EASE := 3.6
## How far the arm may stretch. Fully straight arms snap; a little slack keeps the elbow alive.
const _STRETCH := 0.97

var _goal := Marker3D.new()
var _elbow := Marker3D.new()
var _wanted := 0.0
var _shoulder_bone := -1
var _wrist_bone := -1
var _palm_bone := -1
## From the wrist to the palm as last drawn, in the world.
var _palm := Vector3.ZERO
var _length := 0.6
var _strain := 1.0


## Attaches it to a skeleton. [param side] is [code]l[/code] or [code]r[/code]. Returns null if
## the skeleton has no such arm.
static func attach(skeleton: Skeleton3D, side: String) -> ArmReach:
	var upper := skeleton.find_bone("upperarm_%s" % side)
	var lower := skeleton.find_bone("lowerarm_%s" % side)
	var hand := skeleton.find_bone("wrist_%s" % side)
	if upper < 0 or lower < 0 or hand < 0:
		return null
	var arm := ArmReach.new()
	arm._shoulder_bone = upper
	arm._wrist_bone = hand
	arm._palm_bone = skeleton.find_bone("hand_%s" % side)
	arm.modification_processed.connect(arm.note_palm)
	arm._length = (
		skeleton.get_bone_rest(lower).origin.length() + skeleton.get_bone_rest(hand).origin.length()
	)
	arm.influence = 0.0
	skeleton.add_child(arm)
	for marker: Marker3D in [arm._goal, arm._elbow]:
		marker.top_level = true
		marker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		arm.add_child(marker)
	arm.setting_count = 1
	arm.set_root_bone_name(0, "upperarm_%s" % side)
	arm.set_middle_bone_name(0, "lowerarm_%s" % side)
	arm.set_end_bone_name(0, "wrist_%s" % side)
	arm.set_target_node(0, arm.get_path_to(arm._goal))
	arm.set_pole_node(0, arm.get_path_to(arm._elbow))
	return arm


## Call every frame while the hand should be at [param point]. The elbow bends towards
## [param elbow], a direction in the world.
func reach(point: Vector3, elbow: Vector3) -> void:
	var skeleton := get_skeleton()
	var shoulder := skeleton.global_transform * skeleton.get_bone_global_pose(_shoulder_bone).origin
	var arm := point - shoulder
	_strain = 1.0 - smoothstep(_length * 1.15, _length * 1.6, arm.length())
	# The bone that is steered is the wrist; it is the palm that has to arrive.
	arm -= _palm
	_goal.global_position = shoulder + arm.limit_length(_length * _STRETCH)
	_elbow.global_position = shoulder + arm * 0.5 + elbow * 0.4
	_wanted = 1.0


## The place nearest to [param point] at which this palm can still arrive.
func nearest(point: Vector3) -> Vector3:
	var skeleton := get_skeleton()
	var shoulder := skeleton.global_transform * skeleton.get_bone_global_pose(_shoulder_bone).origin
	return shoulder + (point - _palm - shoulder).limit_length(_length * _STRETCH) + _palm


func let_go() -> void:
	_wanted = 0.0


func _process(delta: float) -> void:
	influence = move_toward(influence, _wanted * _strain, _EASE * delta)
	active = influence > 0.0


## Bent poses can only be read right after they have been made. Whatever turns the hand after this
## arm has brought it says so by calling this again.
func note_palm() -> void:
	if _palm_bone < 0:
		return
	var skeleton := get_skeleton()
	var wrist := skeleton.get_bone_global_pose(_wrist_bone).origin
	var palm := skeleton.get_bone_global_pose(_palm_bone).origin
	_palm = skeleton.global_basis * (palm - wrist)
