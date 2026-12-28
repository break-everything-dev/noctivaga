class_name HumptRushState
extends HumptState
## Runs in with his long arms swinging, draws back with a roar, and strikes once.

enum Phase { RUN, TELL, SWING, RECOVER }

var _prey: Node3D
var _phase := Phase.RUN
var _phase_time := 0.0
var _tell := 0.0


func enter(message: Dictionary = {}) -> void:
	_prey = message.get("prey") as Node3D
	if not is_instance_valid(_prey):
		go_by_awareness()
		return
	man.animator.stop_action()
	man.quarry = _prey
	man.animator.look_at(_prey)
	man.voice(&"humpt_rush")
	_begin(Phase.RUN)


func exit() -> void:
	man.quarry = null
	man.fist.deactivate()
	if _phase == Phase.RUN or _phase == Phase.TELL:
		AttackTurn.cancel(man)
	man.animator.look_at(null)
	man.animator.stop_action()
	if man.band != null:
		man.band.end_turn(man)


func physics_tick(delta: float) -> void:
	if not is_instance_valid(_prey):
		go_by_awareness()
		return
	_phase_time += delta
	var to_prey := man.offset_to(_prey.global_position)
	match _phase:
		Phase.RUN:
			_run(to_prey, delta)
		Phase.TELL:
			# He may turn while drawing back, but not at the very end.
			var may_turn := _phase_time < _tell * 0.8
			man.mover.stand(delta, to_prey if may_turn else man.mover.forward())
			if _phase_time >= _tell:
				_swing()
		Phase.SWING:
			man.mover.stand(delta)
			if _phase_time >= tuning.swing_time:
				man.fist.deactivate()
				_begin(Phase.RECOVER)
		Phase.RECOVER:
			man.mover.stand(delta)
			if _phase_time >= tuning.swing_recovery:
				go_by_awareness()


func _run(to_prey: Vector3, delta: float) -> void:
	# He has to stop at arm's length, or the arm he draws back would be hidden behind his chest.
	var speed := man.mover.speed()
	var brake_distance := speed * speed / (2.0 * tuning.braking)
	if to_prey.length() - brake_distance > tuning.swing_reach:
		man.mover.travel_to(_prey.global_position, tuning.run_speed, delta, false)
		if _phase_time > tuning.rush_patience:
			go_by_awareness()
		return
	man.mover.stand(delta, to_prey)
	var tell := tuning.swing_tell * Balance.tell_time()
	if not PlayerView.contains(man):
		tell *= tuning.unseen_tell
	if AttackTurn.book(man, tell, tuning.blow_spacing):
		_tell = tell
		man.announce(tell)
		man.voice(&"humpt_roar")
		man.animator.play_blow(&"swing", tell, tuning.swing_time + tuning.swing_recovery * 0.6)
		_begin(Phase.TELL)
	elif _phase_time > tuning.rush_patience:
		go_by_awareness()


func _swing() -> void:
	man.voice(&"humpt_swing")
	man.mover.flat_velocity += man.mover.forward() * 3.0
	var blow := DamageInfo.create(tuning.swing_damage, &"humpt", man, tuning.swing_stagger)
	man.fist.activate(blow)
	_begin(Phase.SWING)


func _begin(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0
