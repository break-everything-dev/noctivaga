class_name HumptReelState
extends HumptState
## Struck and thrown back.

const _LEAST := 0.4
const _PUSH := 5.0

var _seconds := 0.0


func enter(message: Dictionary = {}) -> void:
	var info := message["info"] as DamageInfo
	_seconds = maxf(info.stagger, _LEAST)
	man.mover.flat_velocity = info.direction * _PUSH
	man.animator.play(&"hurt", _seconds)


func exit() -> void:
	man.animator.stop_action()


func physics_tick(delta: float) -> void:
	man.mover.stand(delta)
	if man.state_time >= _seconds and not shrink_from_light():
		go_by_awareness()
