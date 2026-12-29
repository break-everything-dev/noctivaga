class_name HugeShape
extends Node3D
## Something that has no business being so large. It walks across behind him, stops, and looks. It
## does nothing else, and nobody ever learns what it was.

## Whoever turned round has seen it.
signal seen

const _WALK := 3.4
const _WATCHES_FOR := 6.5
const _VIEW := 0.42
const _LOOKED_FOR := 0.45

## From its hiding place to where it stops, and on to where it is gone.
@export var way: Path3D
@export var stops_at := 1
@export var clips: AnimationPlayer

var _is_seen := false
var _looked := 0.0


func _ready() -> void:
	visible = false
	set_physics_process(false)


func cross() -> void:
	visible = true
	set_physics_process(true)
	if clips == null:
		clips = find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var points := way.curve.point_count
	global_position = way.to_global(way.curve.get_point_position(0))
	for index in range(1, points):
		await _walk_to(way.to_global(way.curve.get_point_position(index)))
		if index == stops_at:
			await _look()
	visible = false
	set_physics_process(false)


func _walk_to(point: Vector3) -> void:
	_play(&"walk")
	Audio.sfx(&"giant_step", self)
	var offset := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	var tween := create_tween()
	var heading := atan2(-offset.x, -offset.z)
	tween.tween_property(self, "rotation:y", lerp_angle(rotation.y, heading, 1.0), 0.9)
	tween.parallel().tween_property(self, "global_position", point, offset.length() / _WALK)
	await tween.finished


func _look() -> void:
	_play(&"look")
	Audio.sfx(&"giant_breath", self)
	Speech.caption(&"caption.hound_breath", self)
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if player != null:
		var offset := player.global_position - global_position
		var tween := create_tween().set_trans(Tween.TRANS_SINE)
		var heading := lerp_angle(rotation.y, atan2(-offset.x, -offset.z), 1.0)
		tween.tween_property(self, "rotation:y", heading, 2.2)
	await get_tree().create_timer(_WATCHES_FOR, false).timeout


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if _is_seen or player == null:
		return
	var offset := (global_position - player.global_position) * Vector3(1.0, 0.0, 1.0)
	_looked = _looked + delta if player.camera.forward().angle_to(offset) < _VIEW else 0.0
	if _looked > _LOOKED_FOR:
		_is_seen = true
		seen.emit()


func _play(clip: StringName) -> void:
	if clips != null and clips.has_animation(clip):
		clips.play(clip, 0.6)
		clips.speed_scale = 0.62
