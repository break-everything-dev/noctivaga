class_name PlayerRestState
extends PlayerState
## Sitting by a fire-hole: vigour and charge come back, and the dark can be watched in peace.

const _SIT_TIME := 1.1
const _STAND_TIME := 0.9

var _time := 0.0
var _is_rising := false


func enter(_message: Dictionary = {}) -> void:
	_time = 0.0
	_is_rising = false
	player.diskos.spin(false)
	player.animator.play(&"sit_down", _SIT_TIME)
	player.vigour.restore()
	player.diskos.refill()


func physics_tick(delta: float) -> void:
	var before := _time
	_time += delta
	player.locomotion.drive(Vector3.ZERO, tuning.walk_speed, delta)
	if _is_rising:
		if _time >= _STAND_TIME:
			go(&"Move")
	elif before < _SIT_TIME and _time >= _SIT_TIME:
		player.animator.play(&"sit")
	elif _time > _SIT_TIME and player.wish().length() > 0.3:
		_is_rising = true
		_time = 0.0
		player.animator.play(&"stand_up", _STAND_TIME)
