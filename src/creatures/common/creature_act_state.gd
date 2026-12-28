class_name CreatureActState
extends CreatureState
## Does what a chapter asked for: walks somewhere or plays an animation.

signal finished

const _CLOSE_ENOUGH := 0.4
## Seconds without progress before it counts as arrived, so that a scene never hangs on a pebble.
const _PATIENCE := 2.0

var _point := Vector3.ZERO
var _speed := 0.0
var _is_walking := false
var _left := 0.0
var _best := INF
var _stuck_for := 0.0


func enter(message: Dictionary = {}) -> void:
	_is_walking = message.has("point")
	_best = INF
	_stuck_for = 0.0
	if _is_walking:
		_point = message["point"]
		_speed = message["speed"]
		creature.animator.stop_action()
	else:
		var animation := message["animation"] as StringName
		creature.animator.play(animation)
		_left = creature.animator.length_of(animation)


func exit() -> void:
	finished.emit()


func physics_tick(delta: float) -> void:
	if not _is_walking:
		creature.mover.stand(delta)
		_left -= delta
		if _left <= 0.0:
			go(machine.initial.name)
		return
	var left := creature.mover.travel_to(_point, _speed, delta)
	_stuck_for = 0.0 if left < _best - 0.02 else _stuck_for + delta
	_best = minf(_best, left)
	if left <= _CLOSE_ENOUGH or _stuck_for > _PATIENCE:
		go(machine.initial.name)
