class_name HerStone
extends Node3D
## The stone that Naani never puts down.
##
## Mostly it lies shut in her right hand. In chapter 5 she holds it over her shoulder, ready to
## throw, on an arm that is getting tired.

const _SIDE := 0.27
const _HIGH := Vector3(0.0, 1.88, 0.10)
## Where the fingers close, seen from the hand.
const _IN_FIST := Vector3(-0.02, 0.026, 0.006)
const _LOW := Vector3(0.0, 1.32, -0.24)

## Her, or whoever plays her in a scene.
@export var naani: Node3D

## Where her shut hand rests, if a scene lays it somewhere.
@export var rests_on: Node3D

## 1 is held high, 0 is at her side.
var raised := 0.0
## 0 fresh, 1 can hardly hold it up.
var weariness := 0.0

var _arm: ArmReach
var _fist: Fist
var _bones: Skeleton3D
var _shown := 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	if _bones == null:
		_find_her_hand()
	_shown = move_toward(_shown, raised, delta * 1.6)
	var body := naani.get_global_transform_interpolated()
	var clock := Time.get_ticks_msec() * 0.001
	var tremble := Vector3(sin(clock * 21.0), sin(clock * 27.0 + 1.0), 0.0) * 0.006 * weariness
	var height := _HIGH.lerp(_LOW, clampf(weariness, 0.0, 1.0) * 0.55) + tremble
	var hand := body * (height + Vector3(_SIDE, 0.0, 0.0))
	if _arm != null:
		if _shown > 0.02:
			_arm.reach(hand, body.basis.x * 0.7 + body.basis.z * 0.6)
		elif rests_on != null:
			_arm.reach(rests_on.global_position, body.basis.x * 0.8 + Vector3.DOWN * 0.4)
		else:
			_arm.let_go()
	if _bones != null:
		if _fist == null and (_arm == null or not _arm.active):
			_lie_in_her_hand()
		return
	var at_side := body * Vector3(_SIDE + 0.06, 0.78, -0.05)
	global_position = at_side.lerp(hand, smoothstep(0.0, 1.0, _shown))


## Her hand opens, and the stone is anybody's.
func let_go() -> void:
	set_process(false)
	if _fist != null:
		_fist.active = false


## She has it again.
func take_up() -> void:
	set_process(true)
	if _fist != null:
		_fist.active = true


func _find_her_hand() -> void:
	var found := naani.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	_bones = found[0] as Skeleton3D
	_arm = ArmReach.attach(_bones, "r")
	var clips := naani.find_children("*", "AnimationPlayer", true, false)
	_fist = Fist.attach(_bones, clips[0] as AnimationPlayer if not clips.is_empty() else null, "r")
	# A hand can only be read right after it has been moved.
	if _fist != null:
		_fist.modification_processed.connect(_lie_in_her_hand)
	elif _arm != null:
		_arm.modification_processed.connect(_lie_in_her_hand)


func _lie_in_her_hand() -> void:
	if not is_processing():
		return
	var bone := _bones.find_bone("hand_r")
	var palm := _bones.global_transform * _bones.get_bone_global_pose(bone)
	global_position = palm * _IN_FIST
	global_basis = palm.basis.orthonormalized()


## Knocks the Word with it on whatever is near. She answers him this way, and once more later.
func knock(word: WordRhythm) -> void:
	var before := 0.0
	for index in word.beats.size():
		var wait := word.beats[index] - before
		before = word.beats[index]
		if wait > 0.0:
			var tween := create_tween()
			tween.tween_interval(wait)
			await tween.finished
		var is_heavy := word.weights[index] > 0.7
		Audio.sfx(&"stone_knock_heavy" if is_heavy else &"stone_knock_light", global_position)
		Events.aether_beat.emit(global_position, word.weights[index], self)
