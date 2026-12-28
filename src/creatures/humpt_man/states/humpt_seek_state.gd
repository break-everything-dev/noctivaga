class_name HumptSeekState
extends HumptState
## He has noticed something and comes to see what it is, a little at a time.

const _ARRIVED := 1.6
const _PAUSE := Vector2(0.7, 1.8)
const _STRETCH := Vector2(1.4, 3.0)

var _until_change := 0.0
var _is_walking := false


func enter(_message: Dictionary = {}) -> void:
	man.animator.stop_action()
	man.voice(&"humpt_mutter")
	_is_walking = false
	_until_change = randf_range(_PAUSE.x, _PAUSE.y)


func think(_passed: float) -> void:
	if shrink_from_light():
		return
	var awareness := man.senses.state
	if awareness == Senses.Awareness.HUNTING:
		go(&"Stalk")
	elif awareness == Senses.Awareness.UNAWARE:
		go(&"Loiter")


func physics_tick(delta: float) -> void:
	_until_change -= delta
	if _until_change <= 0.0:
		_is_walking = not _is_walking
		var span := _STRETCH if _is_walking else _PAUSE
		_until_change = randf_range(span.x, span.y)
	var goal := man.senses.last_known
	var wants_to_go := man.senses.state >= Senses.Awareness.SEEKING
	if _is_walking and wants_to_go and man.distance_to(goal) > _ARRIVED:
		man.mover.travel_to(goal, tuning.walk_speed, delta)
	else:
		man.mover.stand(delta, man.offset_to(goal))
