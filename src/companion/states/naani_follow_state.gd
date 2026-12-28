class_name NaaniFollowState
extends NaaniState
## Goes with him: beside him when there is room, behind him when there is not, out of his way
## always. Gets low when he does, and when she has heard something near.

const _AT_EASE := 5.0
## Below this speed her body turns to him, or to what she hears, rather than to the way.
const _SLOW := 0.4
const _LET_GO_CHANCE := 0.4

var _is_moving := false
var _still_for := 0.0


func enter(message: Dictionary = {}) -> void:
	naani.animator.stop_action()
	_is_moving = false
	_still_for = 0.0
	naani.wayfinder.stuck_for = 0.0
	if message.get("let_go", false) and randf() < _LET_GO_CHANCE and naani.is_at_peace():
		Speech.bark(&"naani_hand_dropped", naani)


func exit() -> void:
	naani.set_crouched(false)


func physics_tick(delta: float) -> void:
	var him := naani.him()
	if him == null or not naani.follows:
		stand(delta)
		return
	if him.states.is_in(&"Rest") and naani.is_at_peace():
		go(&"Rest")
		return
	var wayfinder := naani.wayfinder
	wayfinder.update(him, delta)
	naani.set_crouched(_wants_to_crouch(him))
	var left := wayfinder.distance()
	_decide_to_move(him, left)
	wayfinder.notice_progress(_is_moving, delta)
	if _is_moving:
		_still_for = 0.0
		move(wayfinder.velocity(him, _top_speed(him, left)), delta, _facing(him))
	else:
		_still_for += delta
		var aside := wayfinder.step_aside(him)
		if aside.is_zero_approx():
			stand(delta, _restful_facing(him))
		else:
			move(aside, delta, naani.flat_to(him.global_position))
	_catch_up_unseen(him)


func _wants_to_crouch(him: Player) -> bool:
	if naani.is_hiding():
		return true
	return him.stance == Player.Stance.CROUCH and naani.wayfinder.distance() < 6.0


## Starts late and stops early, so that she neither hovers nor twitches.
func _decide_to_move(him: Player, left: float) -> void:
	var is_he_walking := him.locomotion.speed() > 0.5
	var starts_after := tuning.starts_after if is_he_walking else tuning.starts_after_still
	if naani.ears.nearest_hunter() != null:
		starts_after = 0.8
	if _is_moving:
		_is_moving = left > tuning.stops_within or is_he_walking
	else:
		_is_moving = left > starts_after


func _top_speed(him: Player, left: float) -> float:
	if naani.is_crouched:
		return gait.crouch_speed * (1.35 if left > 3.0 else 1.05)
	if left > tuning.hurry_from:
		return tuning.hurry_speed
	return maxf(gait.sprint_speed if left > 2.5 else him.locomotion.speed() + 0.8, gait.walk_speed)


func _facing(him: Player) -> Vector3:
	# In step beside him she looks where they are both going.
	if naani.wayfinder.distance() < 1.2 and him.locomotion.speed() > 0.8:
		return him.locomotion.flat_velocity
	return Vector3.ZERO


## Standing, she turns to what worries her, else after a while a little towards him.
func _restful_facing(him: Player) -> Vector3:
	var worry := naani.ears.worry
	if worry != null and is_instance_valid(worry):
		return naani.flat_to(worry.global_position)
	var to_him := naani.flat_to(him.global_position)
	if _still_for < 1.2 or to_him.length() > _AT_EASE:
		return Vector3.ZERO
	return (to_him.normalized() - him.global_basis.z).normalized()


## If she was held up far behind, she comes out of the dark nearer to him, never in view.
func _catch_up_unseen(him: Player) -> void:
	var left := naani.global_position.distance_to(him.global_position)
	var is_stuck := naani.wayfinder.stuck_for > tuning.stuck_time and left > tuning.stuck_from
	if not is_stuck and left < tuning.lost_from:
		return
	if PlayerView.sees(naani, 55.0):
		return
	var spot := naani.wayfinder.hidden_return(him)
	if spot.is_finite() and spot.distance_to(him.global_position) < left - 2.0:
		naani.global_position = spot
		naani.locomotion.halt()
		naani.locomotion.flat_velocity = him.locomotion.flat_velocity
		naani.wayfinder.stuck_for = 0.0
		naani.reset_physics_interpolation()
