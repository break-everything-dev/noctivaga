class_name GiantWorkState
extends GiantState
## His round: from kiln to kiln, a while at each. The pauses are what makes it possible to pass.

const _ARRIVED := 1.6
const _PATIENCE := 45.0

var _next := 0
var _work_left := 0.0
var _walked_for := 0.0


func enter(_message: Dictionary = {}) -> void:
	giant.animator.stop_action()
	_walked_for = 0.0
	_work_left = 0.0


func physics_tick(delta: float) -> void:
	if _work_left > 0.0:
		_work_left -= delta
		giant.mover.stand(delta, _facing())
		if _work_left <= 0.0:
			_next = (_next + 1) % maxi(giant.work_places.size(), 1)
			_walked_for = 0.0
			giant.animator.stop_action()
		return
	var goal := giant.home.origin
	if not giant.work_places.is_empty():
		goal = giant.work_places[_next].global_position
	_walked_for += delta
	if giant.carries and giant.mover.speed() > 0.5:
		giant.animator.show_gait(&"carry_walk")
	if giant.mover.travel_to(goal, tuning.walk_speed, delta) < _ARRIVED or _walked_for > _PATIENCE:
		_work_left = randf_range(tuning.work_time.x, tuning.work_time.y)
		giant.voice(&"giant_work")


## At a kiln he faces the way its marker faces.
func _facing() -> Vector3:
	if giant.work_places.is_empty():
		return -giant.home.basis.z
	return -giant.work_places[_next].global_basis.z
