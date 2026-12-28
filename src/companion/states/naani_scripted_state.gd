class_name NaaniScriptedState
extends NaaniState
## Walks to a point by herself, for scenes.

signal arrived

const _CLOSE_ENOUGH := 0.15
const _SLOW_WITHIN := 0.8
const _PATIENCE := 1.6

var _point := Vector3.ZERO
var _speed := 0.0
var _stuck_for := 0.0
var _best := INF


func enter(message: Dictionary = {}) -> void:
	_point = message["point"]
	_speed = message["speed"]
	_stuck_for = 0.0
	_best = INF
	naani.set_crouched(false)
	naani.animator.stop_action()


func exit() -> void:
	arrived.emit()


func physics_tick(delta: float) -> void:
	var offset := naani.flat_to(_point)
	var distance := offset.length()
	var slowing := clampf(distance / _SLOW_WITHIN, 0.35, 1.0)
	move(offset.normalized() * _speed * slowing, delta)
	_stuck_for = 0.0 if distance < _best - 0.01 else _stuck_for + delta
	_best = minf(_best, distance)
	if distance <= _CLOSE_ENOUGH or _stuck_for > _PATIENCE:
		# Scenes decide what she does next; until then she waits where she is.
		go(&"Act", {"animation": &""})
