class_name SilentGlideState
extends SilentState
## On its way, wherever that is. It has been walking there for longer than there have been men.

const _AHEAD := 2.5

var _along := 0.0
var _way := 1.0


func enter(_message: Dictionary = {}) -> void:
	silent.animator.stop_action()
	if silent.route != null:
		var here := silent.route.to_local(silent.global_position)
		_along = silent.route.curve.get_closest_offset(here)


func physics_tick(delta: float) -> void:
	if silent.route == null:
		_stand_where_placed(delta)
		return
	var curve := silent.route.curve
	var length := curve.get_baked_length()
	var goal := silent.route.to_global(curve.sample_baked(_along))
	# The mark on the path waits, so that it glides back to its way after a detour.
	if silent.distance_to(goal) < _AHEAD:
		_along += tuning.walk_speed * _way * delta
	if silent.goes_round:
		_along = fposmod(_along, length)
	elif _along <= 0.0 or _along >= length:
		_along = clampf(_along, 0.0, length)
		_way = -_way
	silent.mover.travel_to(goal, tuning.walk_speed, delta, false)


func _stand_where_placed(delta: float) -> void:
	if silent.distance_to(silent.home.origin) > 1.0:
		silent.mover.travel_to(silent.home.origin, tuning.walk_speed, delta)
	else:
		silent.mover.stand(delta, -silent.home.basis.z)
