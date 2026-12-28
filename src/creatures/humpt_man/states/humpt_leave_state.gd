class_name HumptLeaveState
extends HumptState
## Alone, he is not brave. He goes, looking back.

const _LOOK_BACK_EVERY := 3.2
const _LOOK_BACK_FOR := 0.9

var _away := Vector3.FORWARD


func enter(_message: Dictionary = {}) -> void:
	man.animator.stop_action()
	man.voice(&"humpt_mutter")
	var from := man.senses.last_known
	_away = -man.offset_to(from).normalized()
	if _away.is_zero_approx():
		_away = man.mover.forward()
	Events.awareness_changed.emit(man, Senses.Awareness.RETURNING)


func physics_tick(delta: float) -> void:
	var from := man.senses.last_known
	if fmod(man.state_time, _LOOK_BACK_EVERY) < _LOOK_BACK_FOR and man.state_time > 1.0:
		man.mover.stand(delta, man.offset_to(from))
	else:
		man.mover.travel_to(man.global_position + _away * 8.0, tuning.run_speed * 0.7, delta, false)
	if man.distance_to(from) > tuning.gone_after and not PlayerView.sees(man, 60.0):
		man.departed.emit(man)
		man.queue_free()
