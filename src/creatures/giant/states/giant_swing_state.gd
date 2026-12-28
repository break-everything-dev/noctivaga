class_name GiantSwingState
extends GiantState
## He lifts his arm. It takes a long time to go up, and it comes down in one place.

enum Phase { WAIT, TELL, FALL, RECOVER }

const _WAIT_AT_MOST := 1.5

var _prey: Node3D
var _phase := Phase.WAIT
var _phase_time := 0.0
var _tell := 0.0


func enter(message: Dictionary = {}) -> void:
	_prey = message.get("prey") as Node3D
	giant.quarry = _prey
	_begin(Phase.WAIT)


func exit() -> void:
	super()
	giant.quarry = null
	giant.fist.deactivate()
	giant.animator.stop_action()
	if _phase < Phase.FALL:
		AttackTurn.cancel(giant)


func physics_tick(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.WAIT:
			_wait(delta)
		Phase.TELL:
			var may_turn := is_instance_valid(_prey) and _phase_time < _tell - tuning.aim_locked
			var facing := giant.mover.forward()
			if may_turn:
				facing = giant.offset_to(_prey.global_position)
			giant.mover.stand(delta, facing)
			if _phase_time >= _tell:
				_strike()
		Phase.FALL:
			giant.mover.stand(delta)
			if _phase_time >= tuning.swing_time:
				giant.fist.deactivate()
				_begin(Phase.RECOVER)
		Phase.RECOVER:
			giant.mover.stand(delta)
			if _phase_time >= tuning.swing_recovery:
				go_by_awareness()


func _wait(delta: float) -> void:
	giant.mover.stand(delta)
	var tell := tuning.swing_tell * Balance.tell_time()
	if not PlayerView.contains(giant, 55.0):
		tell *= tuning.unseen_tell
	if AttackTurn.book(giant, tell, tuning.blow_spacing):
		_tell = tell
		giant.announce(tell)
		giant.voice(&"giant_groan")
		giant.animator.play(&"swing", tell + tuning.swing_time + tuning.swing_recovery * 0.7, 0.3)
		_begin(Phase.TELL)
	elif _phase_time > _WAIT_AT_MOST:
		go(&"Chase")


func _strike() -> void:
	giant.voice(&"giant_swing")
	Audio.sfx(&"giant_slam", giant.fist.global_position)
	Events.camera_shaken.emit(tuning.swing_shake, giant.fist.global_position)
	giant.fist.activate(
		DamageInfo.create(tuning.swing_damage, &"giant", giant, tuning.swing_stagger)
	)
	_begin(Phase.FALL)


func _begin(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0
