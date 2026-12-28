class_name HerStone
extends Node3D
## The stone that Naani never puts down.
##
## Mostly it lies shut in her right hand. In chapter 5 she holds it over her shoulder, ready to
## throw, on an arm that is getting tired.

const _SIDE := 0.24
const _HIGH := Vector3(0.0, 2.02, 0.16)
const _LOW := Vector3(0.0, 1.32, -0.24)

@export var naani: Naani

## 1 is held high, 0 is at her side.
var raised := 0.0
## 0 fresh, 1 can hardly hold it up.
var weariness := 0.0

var _arm: ArmReach
var _shown := 0.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	if _arm == null and naani.animator.skeleton != null:
		_arm = ArmReach.attach(naani.animator.skeleton, "r")
	_shown = move_toward(_shown, raised, delta * 1.6)
	var body := naani.get_global_transform_interpolated()
	var clock := Time.get_ticks_msec() * 0.001
	var tremble := Vector3(sin(clock * 21.0), sin(clock * 27.0 + 1.0), 0.0) * 0.006 * weariness
	var height := _HIGH.lerp(_LOW, clampf(weariness, 0.0, 1.0) * 0.55) + tremble
	var hand := body * (height + Vector3(_SIDE, 0.0, 0.0))
	if _arm != null:
		if _shown > 0.02:
			_arm.reach(hand, body.basis.x * 0.8 + Vector3.DOWN * 0.2)
		else:
			_arm.let_go()
		var skeleton := naani.animator.skeleton
		var bone := skeleton.find_bone("hand_r")
		var palm := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
		global_position = palm * Vector3(0.0, 0.09, 0.03)
		global_basis = palm.basis.orthonormalized()
		return
	var at_side := body * Vector3(_SIDE + 0.06, 0.78, -0.05)
	global_position = at_side.lerp(hand, smoothstep(0.0, 1.0, _shown))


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
