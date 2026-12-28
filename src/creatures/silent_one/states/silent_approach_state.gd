class_name SilentApproachState
extends SilentState
## It comes. It does not hurry, and it does not stop for anything but the dark.

const _ARRIVED := 1.2

var _stood_for := 0.0
var _rest := 0.0


## [code]rest[/code] is how long it stands before it follows again.
func enter(message: Dictionary = {}) -> void:
	silent.animator.stop_action()
	_stood_for = 0.0
	_rest = message.get("rest", 0.0)


func think(passed: float) -> void:
	var awareness := silent.senses.state
	if awareness == Senses.Awareness.RETURNING or awareness == Senses.Awareness.UNAWARE:
		go(&"Glide")
		return
	if silent.distance_to(silent.senses.last_known) < _ARRIVED:
		_stood_for += passed
		if _stood_for > tuning.interest_time:
			silent.senses.forget()
			go(&"Glide")
			return
	var prey := silent.senses.target
	if _rest <= 0.0 and is_instance_valid(prey) and silent.senses.is_target_visible:
		if silent.distance_to(prey.global_position) < tuning.grasp_range:
			go(&"Grasp", {"prey": prey})


func physics_tick(delta: float) -> void:
	_rest -= delta
	var goal := silent.senses.last_known
	if _rest > 0.0 or silent.distance_to(goal) < _ARRIVED:
		silent.mover.stand(delta, silent.offset_to(goal))
		return
	var pace := tuning.certain_speed if silent.is_certain() else tuning.approach_speed
	silent.mover.travel_to(goal, pace, delta, false)
