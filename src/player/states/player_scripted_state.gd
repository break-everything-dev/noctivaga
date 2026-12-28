class_name PlayerScriptedState
extends PlayerState
## Walks to a point on his own, for cutscenes.

signal arrived

const _CLOSE_ENOUGH := 0.15
const _SLOW_WITHIN := 0.9
## Seconds without progress before he gives up, so that a scene can never hang on a pebble.
const _PATIENCE := 1.5

var _point := Vector3.ZERO
var _speed := 0.0
var _stuck_for := 0.0
var _best := INF


func enter(message: Dictionary = {}) -> void:
	_point = message["point"]
	_speed = message["speed"]
	_stuck_for = 0.0
	_best = INF
	player.set_stance(Player.Stance.STAND)
	player.animator.stop_action()


func exit() -> void:
	# Later, because whoever waits may ask for the next state, and this change is not over yet.
	arrived.emit.call_deferred()


func physics_tick(delta: float) -> void:
	var offset := (_point - player.global_position) * Vector3(1.0, 0.0, 1.0)
	var distance := offset.length()
	var wish := offset.normalized() * clampf(distance / _SLOW_WITHIN, 0.35, 1.0)
	player.locomotion.drive(wish, _speed, delta)
	player.locomotion.face(wish, delta)
	player.animator.move(player.locomotion.flat_velocity, &"stand")
	_stuck_for = 0.0 if distance < _best - 0.01 else _stuck_for + delta
	_best = minf(_best, distance)
	if distance <= _CLOSE_ENOUGH or _stuck_for > _PATIENCE:
		go(&"Move")
