class_name HumptLoiterState
extends HumptState
## Nothing to hurt just now: he shuffles about, stands, and smells the air.

const _ARRIVED := 1.0
const _PATIENCE := 12.0

var _goal := Vector3.ZERO
var _linger_left := 0.0
var _walked_for := 0.0


func enter(_message: Dictionary = {}) -> void:
	man.animator.stop_action()
	man.animator.look_at(null)
	_linger(randf_range(0.3, tuning.linger_time.y))


func think(_passed: float) -> void:
	shrink_from_light()


func physics_tick(delta: float) -> void:
	if _linger_left > 0.0:
		_linger_left -= delta
		man.mover.stand(delta)
		if _linger_left <= 0.0:
			_set_out()
		return
	_walked_for += delta
	if man.mover.travel_to(_goal, tuning.walk_speed, delta) < _ARRIVED or _walked_for > _PATIENCE:
		_linger(randf_range(tuning.linger_time.x, tuning.linger_time.y))


func _set_out() -> void:
	man.animator.stop_action()
	_walked_for = 0.0
	_goal = man.band.next_haunt() if man.band != null else man.home.origin


func _linger(seconds: float) -> void:
	_linger_left = seconds
	if randf() < 0.6:
		man.animator.play(&"sniff", 0.0, 0.3)
		man.voice(&"humpt_sniff")
