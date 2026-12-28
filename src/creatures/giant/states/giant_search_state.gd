class_name GiantSearchState
extends GiantState
## Something was there. He comes, bends down, and looks under things, slowly from side to side.

const _NEAR := 6.5
const _NEXT_LOOK := 7.0
const _BEND_TIME := 0.9
const _SWEEP_RATE := 1.5

var _goal := Vector3.ZERO
var _looking_for := -1.0
var _looks_left := 0
var _patience := 0.0


func enter(_message: Dictionary = {}) -> void:
	giant.animator.stop_action()
	giant.voice(&"giant_wonder")
	_goal = giant.senses.last_known
	_looks_left = tuning.searches
	_looking_for = -1.0
	_patience = 0.0


func think(_passed: float) -> void:
	if giant.senses.state == Senses.Awareness.HUNTING:
		giant.voice(&"giant_notice")
		go(&"Chase")
	elif _looking_for < 0.0:
		_goal = giant.senses.last_known


func physics_tick(delta: float) -> void:
	if _looking_for < 0.0:
		_patience += delta
		var left := giant.distance_to(_goal)
		if left < _NEAR or _patience > 14.0:
			_looking_for = 0.0
			giant.animator.play(&"look", tuning.stoop_time, 0.4)
		else:
			giant.mover.travel_to(_goal, tuning.search_speed, delta, false)
		return
	_looking_for += delta
	giant.mover.stand(delta, giant.offset_to(_goal))
	var bend := smoothstep(0.0, _BEND_TIME, _looking_for)
	bend *= 1.0 - smoothstep(tuning.stoop_time - _BEND_TIME, tuning.stoop_time, _looking_for)
	giant.stoop(bend, deg_to_rad(tuning.sweep) * sin(_looking_for * _SWEEP_RATE) * bend)
	if _looking_for >= tuning.stoop_time:
		_look_elsewhere()


func _look_elsewhere() -> void:
	_looks_left -= 1
	if _looks_left <= 0:
		giant.senses.forget()
		go(&"Work")
		return
	var turn := randf_range(0.7, 1.4) * (1.0 if randf() < 0.5 else -1.0)
	var ahead := giant.mover.forward().rotated(Vector3.UP, turn)
	_goal = giant.global_position + ahead * (_NEAR + _NEXT_LOOK)
	_looking_for = -1.0
	_patience = 8.0
