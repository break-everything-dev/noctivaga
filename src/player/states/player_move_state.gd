class_name PlayerMoveState
extends PlayerState
## Standing, walking, running, creeping: the state everything else returns to.

## A stick rarely reaches its rim in every direction.
const _FULL_PUSH := 0.95
const _HARDLY_MOVING := 0.3
## Share of breath or vigour below which he stands bent.
const _SPENT := 0.35

var _wanted_spin := false


func enter(_message: Dictionary = {}) -> void:
	player.animator.stop_action()


func exit() -> void:
	player.stones.lower()
	player.hearing.set_active(false)


func physics_tick(delta: float) -> void:
	_update_modes()
	_update_spin()
	var wish := player.wish()
	var is_sprinting := _update_sprint(wish, delta)
	player.locomotion.drive(wish.normalized(), _speed_for(wish.length(), is_sprinting), delta)
	_turn(wish, delta)
	player.animator.move(player.locomotion.flat_velocity, _gait())
	if not check_fall():
		_answer()


func _update_modes() -> void:
	var input := player.input
	if player.stance == Player.Stance.CROUCH and input.take(&"sprint"):
		input.release(&"crouch")  # whoever wants to run gets up
	var may_hide := not player.bond.is_carrying()
	var wants_low := input.wants(&"crouch") or player.bond.pulls_down
	var stance := Player.Stance.CROUCH if wants_low and may_hide else Player.Stance.STAND
	if stance != player.stance and (stance == Player.Stance.CROUCH or _has_headroom()):
		player.set_stance(stance)
	player.hearing.set_active(input.wants(&"listen"))
	player.bond.set_reaching(input.wants(&"hand"))


## Acts on changes of the button only, because the disc also stops by itself and for the story.
func _update_spin() -> void:
	var is_wanted := player.input.wants(&"spin")
	if is_wanted == _wanted_spin:
		return
	_wanted_spin = is_wanted
	var is_toggled := player.input.is_toggled(&"spin")
	player.diskos.spin(not player.diskos.spinning if is_toggled else is_wanted)


func _update_sprint(wish: Vector3, delta: float) -> bool:
	var input := player.input
	if wish.length() < tuning.jog_threshold:
		input.release(&"sprint")
		return false
	var may_sprint := (
		player.stance == Player.Stance.STAND
		and not player.stamina.is_winded
		and not player.is_listening()
		and not player.stones.is_aiming()
		and not player.bond.is_busy()
	)
	if not (input.wants(&"sprint") and may_sprint):
		return false
	player.stamina.spend(tuning.sprint_cost * delta)
	return true


## Speed for a stick pushed this far. Up to the threshold it covers every pace of walking, beyond
## it the way from a walk to a jog.
func _speed_for(push: float, is_sprinting: bool) -> float:
	if is_sprinting:
		return tuning.sprint_speed
	var share := minf(push / _FULL_PUSH, 1.0)
	if player.is_listening():
		return tuning.listen_speed * share
	if player.stones.is_aiming():
		return tuning.aim_speed * share
	if player.bond.is_carrying():
		return tuning.carry_speed * share
	if player.stance == Player.Stance.CROUCH:
		return tuning.crouch_speed * share
	var top := tuning.hand_speed if player.bond.is_holding_hand() else tuning.jog_speed
	if push < tuning.jog_threshold:
		return tuning.walk_speed * push / tuning.jog_threshold
	if player.input.wants(&"walk"):
		return tuning.walk_speed
	var hurry := clampf(inverse_lerp(tuning.jog_threshold, _FULL_PUSH, push), 0.0, 1.0)
	return lerpf(tuning.walk_speed, top, hurry)


func _turn(wish: Vector3, delta: float) -> void:
	# Listening and aiming look where the camera looks, so the feet have to go sideways.
	if player.is_listening() or player.stones.is_aiming():
		player.locomotion.face(player.camera.forward(), delta)
	else:
		player.locomotion.face(wish, delta)


func _gait() -> StringName:
	if player.bond.is_carrying():
		return &"carry"
	if player.is_listening():
		return &"listen"
	if player.stance == Player.Stance.CROUCH:
		return &"crouch"
	if player.stones.is_aiming():
		return &"aim"
	if player.bond.is_holding_hand():
		return &"hand"
	if player.locomotion.is_stumbling:
		return &"stumble"
	return &"winded" if _is_spent() else &"stand"


## Out of breath or badly hurt, he shows it as soon as he stands still.
func _is_spent() -> bool:
	if player.locomotion.speed() > _HARDLY_MOVING:
		return false
	return player.stamina.ratio() < _SPENT or player.vigour.ratio() < _SPENT


func _answer() -> void:
	var input := player.input
	if player.is_listening():
		if input.take(&"call"):
			player.hearing.call_word()
	if input.take(&"guide"):
		player.hearing.pulse_guide()
	player.stones.update(input.is_held(&"throw"))
	if player.stones.is_aiming() or answer_requests():
		return
	var target := player.reach.current
	if target != null and input.take(&"interact"):
		go(&"Use", {"target": target})


func _has_headroom() -> bool:
	return not player.test_move(player.global_transform, Vector3.UP * 0.6)
