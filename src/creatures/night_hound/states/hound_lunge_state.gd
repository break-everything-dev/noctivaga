class_name HoundLungeState
extends HoundState
## One attack: gets into range, crouches and growls, leaps, and has to gather itself afterwards.
##
## The crouch is the promise that makes it fair: nothing lands before it is over, the aim is
## fixed a moment before the leap, and a miss leaves the hound open.

enum Phase { APPROACH, TELL, LEAP, RECOVER }

const _LEAST_FLIGHT := 0.28

var _phase := Phase.APPROACH
var _phase_time := 0.0
var _prey: Node3D
var _last_prey_at := Vector3.ZERO
var _prey_velocity := Vector3.ZERO
var _tell := 0.0
var _recovery := 0.0
var _aim := Vector3.FORWARD


func enter(message: Dictionary = {}) -> void:
	_prey = message.get("prey") as Node3D
	if not is_instance_valid(_prey):
		go_by_awareness()
		return
	_last_prey_at = _prey.global_position
	_prey_velocity = Vector3.ZERO
	hound.quarry = _prey
	hound.animator.look_at(_prey)
	_begin(Phase.APPROACH)


func exit() -> void:
	hound.quarry = null
	hound.jaws.deactivate()
	hound.mover.land()
	hound.set_solid(true)
	hound.animator.look_at(null)
	hound.animator.stop_action()
	if _phase != Phase.RECOVER:
		AttackTurn.cancel(hound)
	if hound.pack != null:
		hound.pack.end_turn(hound)


func physics_tick(delta: float) -> void:
	if not is_instance_valid(_prey):
		go_by_awareness()
		return
	_phase_time += delta
	_watch_prey(delta)
	match _phase:
		Phase.APPROACH:
			_approach(delta)
		Phase.TELL:
			_crouch(delta)
		Phase.LEAP:
			_fly(delta)
		Phase.RECOVER:
			hound.mover.stand(delta, _to_prey() if _phase_time > _recovery * 0.55 else Vector3.ZERO)
			if _phase_time >= _recovery:
				go_by_awareness()


func _approach(delta: float) -> void:
	var distance := _to_prey().length()
	var is_facing := hound.mover.forward().angle_to(_to_prey()) < 0.6
	if distance < tuning.lunge_range.y * 0.92 and distance > tuning.lunge_range.x and is_facing:
		if _begin_tell(distance):
			return
	if _phase_time > tuning.approach_time:
		go_by_awareness()
	elif distance <= tuning.lunge_range.x:
		# Too close to spring: it gives ground without taking its eyes off him.
		hound.mover.sidle(-_to_prey().normalized() * tuning.trot_speed, _to_prey(), delta)
	else:
		hound.mover.travel_to(_prey.global_position, tuning.run_speed * 0.8, delta, false)


func _begin_tell(distance: float) -> bool:
	var tell := tuning.tell_time * Balance.tell_time()
	if not PlayerView.contains(hound):
		tell *= tuning.unseen_tell
	var lands_in := tell + maxf(distance - tuning.jaw_reach, 0.0) / tuning.lunge_speed
	if not AttackTurn.book(hound, lands_in, tuning.blow_spacing):
		return false
	_tell = tell
	hound.announce(lands_in)
	hound.voice(&"hound_growl")
	hound.animator.play(&"growl_crouch", tell)
	_begin(Phase.TELL)
	return true


func _crouch(delta: float) -> void:
	if _phase_time < _tell - tuning.aim_locked:
		_aim = _to_prey() + _prey_velocity * tuning.lead * _to_prey().length() / tuning.lunge_speed
	hound.mover.stand(delta, _aim)
	if _phase_time >= _tell:
		_spring()


func _spring() -> void:
	var reach := clampf(
		_aim.length() + tuning.overshoot, tuning.lunge_range.x, tuning.lunge_range.y
	)
	var seconds := maxf(reach / tuning.lunge_speed, _LEAST_FLIGHT)
	var up := maxf(tuning.gravity * seconds * 0.5, sqrt(2.0 * tuning.gravity * tuning.lunge_height))
	# In the air it is all momentum: it must not stop dead against whoever has just stepped aside.
	hound.set_solid(false)
	hound.mover.leap(_aim.normalized() * tuning.lunge_speed + Vector3.UP * up * 0.8)
	hound.animator.play(&"lunge", seconds + 0.12, 0.05)
	hound.voice(&"hound_lunge")
	var bite := DamageInfo.create(tuning.bite_damage, &"hound", hound, tuning.bite_stagger)
	hound.jaws.activate(bite)
	if not hound.jaws.landed.is_connected(_on_bitten):
		hound.jaws.landed.connect(_on_bitten)
	_begin(Phase.LEAP)


func _fly(delta: float) -> void:
	var before := hound.mover.speed()
	var has_landed := hound.mover.fly(delta)
	if hound.mover.speed() < before * 0.4:
		hound.voice(&"hound_crash")
		_gather_itself(tuning.recovery_after_crash)
	elif has_landed:
		_gather_itself(tuning.recovery)


func _on_bitten(_target: Hurtbox, _info: DamageInfo) -> void:
	hound.voice(&"hound_bite")
	hound.mover.flat_velocity *= 0.25
	hound.animator.play(&"bite", tuning.recovery_after_bite, 0.06)
	_gather_itself(tuning.recovery_after_bite)


func _gather_itself(seconds: float) -> void:
	hound.jaws.deactivate()
	hound.mover.land()
	hound.set_solid(true)
	_recovery = seconds
	_begin(Phase.RECOVER)


func _watch_prey(delta: float) -> void:
	var moved := (_prey.global_position - _last_prey_at) * Vector3(1.0, 0.0, 1.0)
	_prey_velocity = _prey_velocity.lerp(moved / delta, 0.2)
	_last_prey_at = _prey.global_position


func _to_prey() -> Vector3:
	return hound.offset_to(_prey.global_position)


func _begin(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0
