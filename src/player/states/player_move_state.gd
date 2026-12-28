class_name PlayerMoveState
extends PlayerState
## Standing, walking, running, creeping: the state everything else returns to.


func enter(_message: Dictionary = {}) -> void:
	player.animator.stop_action()


func exit() -> void:
	player.stones.lower()
	player.hearing.set_active(false)


func physics_tick(delta: float) -> void:
	_update_modes()
	var wish := player.wish()
	var is_sprinting := _update_sprint(wish, delta)
	player.locomotion.drive(wish, _top_speed(wish, is_sprinting), delta)
	_turn(wish, delta)
	player.animator.move(player.locomotion.flat_velocity, _gait())
	if not check_fall():
		_answer()


func _update_modes() -> void:
	var input := player.input
	var may_hide := not player.bond.is_carrying()
	var wants_low := input.wants(&"crouch") or player.bond.pulls_down
	var stance := Player.Stance.CROUCH if wants_low and may_hide else Player.Stance.STAND
	if stance != player.stance and (stance == Player.Stance.CROUCH or _has_headroom()):
		player.set_stance(stance)
	player.hearing.set_active(input.wants(&"listen"))
	player.bond.set_reaching(input.wants(&"hand"))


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


func _top_speed(wish: Vector3, is_sprinting: bool) -> float:
	var top := tuning.jog_speed if wish.length() >= tuning.jog_threshold else tuning.walk_speed
	if is_sprinting:
		return tuning.sprint_speed
	if player.is_listening():
		top = tuning.listen_speed
	elif player.stones.is_aiming():
		top = tuning.aim_speed
	elif player.bond.is_carrying():
		top = tuning.carry_speed
	elif player.stance == Player.Stance.CROUCH:
		top = tuning.crouch_speed
	elif player.bond.is_holding_hand():
		top = minf(top, tuning.hand_speed)
	return top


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
	return &"hand" if player.bond.is_holding_hand() else &"stand"


func _answer() -> void:
	var input := player.input
	if input.take(&"spin") and not player.is_listening():
		player.diskos.spin(not player.diskos.spinning)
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
