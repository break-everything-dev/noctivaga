class_name HoundReelState
extends HoundState
## Struck: thrown back, off balance, then out of reach for a moment.

const _LEAST := 0.35
const _PUSH := 6.0
const _BACK_OFF := 0.55

var _seconds := 0.0
var _away := Vector3.ZERO


func enter(message: Dictionary = {}) -> void:
	var info := message["info"] as DamageInfo
	_seconds = maxf(info.stagger, _LEAST)
	_away = info.direction
	hound.mover.flat_velocity = info.direction * _PUSH
	hound.animator.play(&"hurt", _seconds)


func exit() -> void:
	hound.animator.stop_action()


func physics_tick(delta: float) -> void:
	if hound.state_time < _seconds:
		hound.mover.stand(delta)
	elif hound.state_time < _seconds + _BACK_OFF:
		hound.animator.stop_action()
		hound.mover.sidle(_away * tuning.trot_speed * 1.3, -_away, delta)
	else:
		go_by_awareness()
