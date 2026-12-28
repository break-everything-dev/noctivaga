class_name StoneThrower
extends Node3D
## Hold to aim, let go to throw. There is always another stone in the Night Land.

signal thrown(stone: Stone)

const STONE := preload("res://src/player/stones/stone.tscn")
## A quick tap throws without showing the arc.
const _ARC_AFTER := 0.14

@export var tuning: StoneTuning
@export var arc: ThrowArc

var _aimed_for := -1.0
var _ready_in := 0.0

@onready var _player := owner as Player


func _physics_process(delta: float) -> void:
	_ready_in -= delta
	if is_aiming():
		_aimed_for += delta


func is_aiming() -> bool:
	return _aimed_for >= 0.0


## Call every tick with the state of the button.
func update(is_held: bool) -> void:
	if is_held and not is_aiming() and _ready_in <= 0.0 and not _player.bond.is_carrying():
		_aimed_for = 0.0
	elif is_aiming() and not is_held:
		_throw()
	arc.visible = is_aiming() and _aimed_for > _ARC_AFTER
	if arc.visible:
		arc.draw_from(_hand(), launch_velocity(), tuning.arc_time)


## Gives up aiming without throwing.
func lower() -> void:
	_aimed_for = -1.0
	arc.visible = false


func launch_velocity() -> Vector3:
	var aim := _player.camera.aim()
	var side := aim.cross(Vector3.UP).normalized()
	return aim.rotated(side, deg_to_rad(tuning.lift)) * tuning.speed


func _throw() -> void:
	lower()
	_ready_in = tuning.cooldown
	_player.animator.play(&"throw", tuning.throw_time)
	Audio.sfx(&"throw", _player.global_position)
	await get_tree().create_timer(tuning.release_delay, false, true).timeout
	var stone: Stone = STONE.instantiate()
	stone.tuning = tuning
	stone.thrower = _player
	stone.position = _hand()
	stone.linear_velocity = launch_velocity()
	stone.angular_velocity = Vector3(randf(), randf(), randf()) * 9.0
	_player.get_parent().add_child(stone)
	thrown.emit(stone)


func _hand() -> Vector3:
	return _player.global_transform * Vector3(0.35, 1.5, -0.35)
