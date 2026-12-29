class_name Bier
extends Node3D
## Where she lies on the moving Road, in a white garment sewn with yellow flowers.
##
## It travels along a path by itself, feet first, towards the light. [member rest] is where Naani is
## held. She wears the dress of the first scene. One hand is shut, and lies where all can see it.

## How far the cloth slides, from her collarbone to her lap.
const _TO_HER_LAP := -0.22
const _GONE := 0.02
const _LYING := &"borrowed/lie"
## Radians that the lids are turned down.
const _SHUT := 1.28

@export var line: Path3D
@export var rest: Node3D
@export var naani: Extra
@export var stone: HerStone
@export var garment: Node3D
## Where her shut hand lies on the cloth, when it is looked at.
@export var fist: Node3D

## Metres per second along the Road, and how fast that changes.
var speed := 0.0
var wanted_speed := 0.0
var _change := 0.6
var _travelled := 0.0
var _drawn_up := 0.0


func _ready() -> void:
	_travelled = line.curve.get_closest_offset(line.to_local(global_position))
	_drawn_up = garment.position.z
	_place()
	cover_her.call_deferred()
	_shut_her_eyes.call_deferred()


func _physics_process(delta: float) -> void:
	speed = move_toward(speed, wanted_speed, _change * delta)
	if speed > 0.0:
		_travelled += speed * delta
		_place()
	naani.global_transform = rest.global_transform


## Begins to move, or comes to rest, within [param seconds].
func roll(to_speed: float, seconds: float) -> void:
	wanted_speed = to_speed
	_change = absf(to_speed - speed) / maxf(seconds, 0.01)


## Puts it so many metres along the Road from where it was placed.
func advance(metres: float) -> void:
	_travelled += metres
	_place()
	reset_physics_interpolation()


## Asleep on the way her lids are only heavy. Here they are quite shut.
func _shut_her_eyes() -> void:
	for node in naani.find_children("*", "AnimationPlayer", true, false):
		var clips := node as AnimationPlayer
		if not clips.has_animation(_LYING):
			continue
		var clip := clips.get_animation(_LYING)
		for track in clip.get_track_count():
			var bone := String(clip.track_get_path(track).get_concatenated_subnames())
			if (
				bone.begins_with("eyelid")
				and clip.track_get_type(track) == Animation.TYPE_ROTATION_3D
			):
				for key in clip.track_get_key_count(track):
					clip.track_set_key_value(track, key, Quaternion(Vector3.RIGHT, _SHUT))


## The cloth is drawn up to her collarbone. It is one stiff shape, so what lies under it is taken
## away instead of being fitted: her arms, her legs and the skirt.
func cover_her() -> void:
	garment.position.z = _drawn_up
	stone.rests_on = null
	_take_away(["upperarm_", "thigh_", "cloak_skirt_", "cloak_hair_"], true)


## One hand on the cloth, for a picture that shows nothing else of her.
func show_her_hand() -> void:
	_take_away(["upperarm_r"], false)
	stone.rests_on = fist


## She sits up, and it has slid down to her lap.
func let_her_sit() -> void:
	garment.position.z = _drawn_up + _TO_HER_LAP
	stone.rests_on = null
	_take_away(["upperarm_", "cloak_hair_"], false)


## Her hand on his cheek, and his over it. From here on neither is let go.
func touch_his_face(him: Player) -> void:
	var his_bones := him.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hers := ArmReach.attach(naani.skeleton(), "l")
	var his := ArmReach.attach(his_bones, "r")
	var her_bones := naani.skeleton()
	var palm := her_bones.find_bone("hand_l")
	var head := his_bones.find_bone("head")
	while is_inside_tree() and is_instance_valid(hers) and is_instance_valid(his):
		var face := his_bones.global_transform * his_bones.get_bone_global_pose(head)
		var towards_her := (naani.global_position - him.global_position).slide(Vector3.UP)
		var cheek := (
			face.origin + towards_her.normalized() * 0.07 + face.basis.y.normalized() * 0.03
		)
		hers.reach(cheek + global_basis.z * -0.07, Vector3.DOWN)
		var hand := her_bones.global_transform * her_bones.get_bone_global_pose(palm)
		his.reach(hand.origin + Vector3.DOWN * 0.03, Vector3.DOWN)
		await get_tree().process_frame


func _take_away(parts: Array[String], is_away: bool) -> void:
	var bones := naani.skeleton()
	if bones == null:
		return
	for index in bones.get_bone_count():
		var title := bones.get_bone_name(index)
		# Of cloth and hair only the lower ends hang through; they are shut at a joint.
		if title.begins_with("cloak_hair") and not title.ends_with("_3"):
			continue
		if title.begins_with("cloak_skirt") and not title.ends_with("_1"):
			continue
		for part in parts:
			if title.begins_with(part):
				bones.set_bone_pose_scale(index, Vector3.ONE * (_GONE if is_away else 1.0))


func _place() -> void:
	var curve := line.curve
	var here := curve.sample_baked(_travelled, true)
	var ahead := curve.sample_baked(_travelled + 1.0, true)
	global_position = line.to_global(here)
	var way := line.global_basis * (ahead - here)
	global_basis = Basis.looking_at(way.normalized(), Vector3.UP)
