class_name SilentRegardState
extends SilentState
## It stops. It turns, slowly, and looks. Nothing else happens for a while.


func enter(_message: Dictionary = {}) -> void:
	silent.animator.play(&"turn", 0.0, 0.5)


func exit() -> void:
	silent.animator.stop_action()


func think(_passed: float) -> void:
	var is_certain := silent.is_certain()
	if silent.state_time < (tuning.certain_regard_time if is_certain else tuning.regard_time):
		return
	match silent.senses.state:
		Senses.Awareness.SEEKING, Senses.Awareness.HUNTING:
			if is_certain:
				silent.voice(&"silent_turn")
				Speech.caption(&"caption.silent_hunts", silent)
			go(&"Approach")
		Senses.Awareness.UNAWARE, Senses.Awareness.RETURNING:
			go(&"Glide")
		_:
			if silent.state_time > tuning.regard_time + tuning.interest_time:
				go(&"Glide")


func physics_tick(delta: float) -> void:
	silent.mover.stand(delta, silent.offset_to(silent.senses.last_known))
