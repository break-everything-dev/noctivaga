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
	var pace := tuning.certain_speed if silent.is_certain() else tuning.approach_speed
	var goal := silent.senses.last_known + _way_ahead(pace)
	if _rest > 0.0 or silent.distance_to(goal) < _ARRIVED:
		silent.mover.stand(delta, silent.offset_to(goal))
		return
	silent.mover.travel_to(goal, pace, delta, false)


## How far its prey will have gone by the time it gets there.
func _way_ahead(pace: float) -> Vector3:
	var prey := silent.senses.target as CharacterBody3D
	if prey == null or not silent.senses.is_target_visible:
		return Vector3.ZERO
	var seconds := silent.distance_to(prey.global_position) / maxf(pace, 0.1)
	return prey.velocity * Vector3(1.0, 0.0, 1.0) * minf(seconds, tuning.foresight)
