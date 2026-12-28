class_name HoundHowlState
extends HoundState
## It has found its prey and tells the night. The howl takes time, and that time is the player's.

const _CALL_AT := 0.35

var _has_called := false


func enter(_message: Dictionary = {}) -> void:
	_has_called = false
	hound.animator.play(&"howl", tuning.howl_time, 0.2)


func exit() -> void:
	hound.animator.stop_action()


func physics_tick(delta: float) -> void:
	hound.mover.stand(delta, hound.offset_to(hound.senses.last_known))
	if not _has_called and hound.state_time >= tuning.howl_time * _CALL_AT:
		_has_called = true
		hound.voice(&"hound_howl")
		if hound.pack != null:
			hound.pack.howl(hound)
	if hound.state_time >= tuning.howl_time:
		go_by_awareness()
