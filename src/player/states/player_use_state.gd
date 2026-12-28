class_name PlayerUseState
extends PlayerState
## Uses an [Interactable]: turns to it, holds the button if it asks for that, then acts.

const _TIME := 0.55
const _REACH_SHARE := 0.45

var _target: Interactable
var _time := 0.0
var _has_used := false


func enter(message: Dictionary = {}) -> void:
	_target = message["target"]
	_time = 0.0
	_has_used = false
	player.animator.play(&"interact", _TIME + _target.hold_seconds)


func physics_tick(delta: float) -> void:
	if not is_instance_valid(_target):
		go(&"Move")
		return
	_time += delta
	var offset := _target.global_position - player.global_position
	player.locomotion.drive(Vector3.ZERO, tuning.walk_speed, delta)
	player.locomotion.face(offset * Vector3(1.0, 0.0, 1.0), delta)
	var due := _TIME * _REACH_SHARE + _target.hold_seconds
	if not _has_used and _target.hold_seconds > 0.0 and not player.input.is_held(&"interact"):
		go(&"Move")
	elif not _has_used and _time >= due:
		_has_used = true
		_target.use(player)
	elif _time >= _TIME + _target.hold_seconds:
		go(&"Move")


func exit() -> void:
	_target = null
