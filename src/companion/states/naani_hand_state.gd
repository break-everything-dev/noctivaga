class_name NaaniHandState
extends NaaniState
## Hand in hand. She keeps to the place his hand gives her, walks in step with him, and draws him
## gently around what she hears.

## How firmly she keeps to her place, in m/s for each metre, and the most she runs to keep it.
const _FIRMNESS := 7.0
const _MOST_EXTRA := 3.2
const _NEAR_ENOUGH := 0.06
const _BLOCKED_AFTER := 0.35
const _AHEAD := 0.42

var _blocked_for := 0.0
var _is_leading := false


func enter(_message: Dictionary = {}) -> void:
	naani.animator.stop_action()
	_blocked_for = 0.0
	if naani.is_at_peace():
		Speech.bark(&"naani_hand_taken", naani)


func exit() -> void:
	naani.set_crouched(false)
	_lead(Vector3.ZERO)
	var him := naani.him()
	if him != null:
		him.bond.pulls_down = false
		if him.bond.companion == naani and not naani.states.is_in(&"Hand"):
			him.drop_hand()


func physics_tick(delta: float) -> void:
	var him := naani.him()
	if him == null or him.bond.companion != naani:
		go(&"Follow")
		return
	naani.wayfinder.trail.follow(him.global_position)
	naani.set_crouched(him.stance == Player.Stance.CROUCH or naani.is_hiding())
	var way_round := _way_round(him)
	_lead(way_round)
	var anchor := him.bond.hand_anchor()
	if not way_round.is_zero_approx():
		# Half a step ahead of him, with her arm stretched back: come, this way.
		anchor += way_round * _AHEAD
	var offset := naani.flat_to(anchor)
	var velocity := him.locomotion.flat_velocity
	if offset.length() > _NEAR_ENOUGH:
		velocity += (offset * _FIRMNESS).limit_length(_MOST_EXTRA)
	_blocked_for = _blocked_for + delta if offset.length() > 1.1 else 0.0
	if _blocked_for > _BLOCKED_AFTER:
		# No room beside him: in his footsteps, with his hand behind his back.
		var crumb := naani.wayfinder.trail.behind(1.0)
		if crumb.is_finite():
			velocity = naani.flat_to(crumb).normalized() * maxf(him.locomotion.speed(), 2.0)
	var facing := -him.global_basis.z
	if him.locomotion.speed() < 0.3 and naani.ears.worry != null:
		facing = naani.flat_to(naani.ears.worry.global_position)
	move(velocity, delta, facing)


func _gait_name() -> StringName:
	return &"crouch" if naani.is_crouched else &"hand"


## The side on which to pass whatever she hears, if he is walking right at it. Zero if the way is
## good.
func _way_round(him: Player) -> Vector3:
	var worry := naani.ears.worry
	if worry == null or not is_instance_valid(worry) or him.locomotion.speed() < 0.5:
		return Vector3.ZERO
	var warning := naani.ears.warning_for(worry)
	var offset := (worry.global_position - him.global_position) * Vector3(1.0, 0.0, 1.0)
	if offset.length() > warning.hides_within * 1.4:
		return Vector3.ZERO
	var heading := him.locomotion.flat_velocity.normalized()
	var angle := heading.signed_angle_to(offset, Vector3.UP)
	if absf(angle) > 0.75:
		return Vector3.ZERO
	return heading.rotated(Vector3.UP, -signf(angle) * 1.1 if angle != 0.0 else 1.1)


## Her hand uses the same gentle force as the House, and gives way to it.
func _lead(direction: Vector3) -> void:
	var him := naani.him()
	if him == null:
		return
	var wants_to := not direction.is_zero_approx()
	if wants_to and (_is_leading or him.pull.current_strength() <= 0.0):
		_is_leading = true
		him.set_pull(direction, tuning.lead)
	elif _is_leading:
		_is_leading = false
		him.set_pull(Vector3.ZERO, 0.0)
