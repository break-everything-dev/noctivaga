class_name HumptDragState
extends HumptState
## Fetches a fallen companion and drags him backwards into the dark. For a moment they are almost
## people.

const _GRASP := 1.5
const _STOOP_TIME := 0.8
const _MOST_TIME := 22.0

## True once he has him by the arms.
var has_hold := false

var _friend: HumptMan
var _held_for := 0.0
var _away := Vector3.FORWARD


func enter(message: Dictionary = {}) -> void:
	_friend = message["friend"] as HumptMan
	has_hold = false
	_held_for = 0.0
	man.animator.stop_action()


func exit() -> void:
	has_hold = false
	if is_instance_valid(_friend) and _friend.bearer == man:
		_friend.bearer = null


func physics_tick(delta: float) -> void:
	if not is_instance_valid(_friend) or man.state_time > _MOST_TIME:
		go_by_awareness()
		return
	var to_friend := man.offset_to(_friend.global_position)
	if not has_hold:
		if to_friend.length() > _GRASP:
			man.mover.travel_to(_friend.global_position, tuning.run_speed * 0.8, delta)
		else:
			_take_hold()
		return
	_held_for += delta
	if _held_for < _STOOP_TIME:
		man.mover.stand(delta, to_friend)
		return
	# Backwards, bent over his friend, with his eyes on whoever did this.
	var facing := to_friend if to_friend.length() > 0.3 else -_away
	man.mover.sidle(_away * tuning.drag_speed, facing, delta)
	var threat := man.senses.last_known
	if man.distance_to(threat) > tuning.gone_after and not PlayerView.sees(man, 60.0):
		_friend.departed.emit(_friend)
		_friend.queue_free()
		if man.band.is_relentless:
			go_by_awareness()
		else:
			man.departed.emit(man)
			man.queue_free()


func _take_hold() -> void:
	has_hold = true
	man.voice(&"humpt_moan")
	var threat := man.senses.last_known
	_away = -man.offset_to(threat).normalized()
	if _away.is_zero_approx():
		_away = -man.mover.forward()
