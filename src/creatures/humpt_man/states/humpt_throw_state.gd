class_name HumptThrowState
extends HumptState
## Picks a stone, draws back far enough for anyone to see it, and throws it in an arc.

var _prey: Node3D
var _tell := 0.0
var _flight := 0.0
var _has_thrown := false
var _last_at := Vector3.ZERO
var _prey_velocity := Vector3.ZERO


func enter(message: Dictionary = {}) -> void:
	_prey = message.get("prey") as Node3D
	_has_thrown = false
	if not is_instance_valid(_prey):
		go_by_awareness()
		return
	_last_at = _prey.global_position
	_prey_velocity = Vector3.ZERO
	_tell = tuning.throw_tell * Balance.tell_time()
	if not PlayerView.contains(man):
		_tell *= tuning.unseen_tell
	_flight = maxf(man.distance_to(_prey.global_position) / tuning.stone_speed, 0.45)
	if not AttackTurn.book(man, _tell + _flight, tuning.blow_spacing):
		go(&"Stalk")
		return
	man.quarry = _prey
	man.announce(_tell + _flight)
	man.voice(&"humpt_grunt")
	man.animator.look_at(_prey)
	man.animator.play_blow(&"throw", _tell, tuning.throw_recovery)


func exit() -> void:
	man.quarry = null
	if not _has_thrown:
		AttackTurn.cancel(man)
	man.animator.look_at(null)
	man.animator.stop_action()
	if man.band != null:
		man.band.end_turn(man)


func think(_passed: float) -> void:
	if not _has_thrown:
		shrink_from_light()


func physics_tick(delta: float) -> void:
	if not is_instance_valid(_prey):
		go_by_awareness()
		return
	var moved := (_prey.global_position - _last_at) * Vector3(1.0, 0.0, 1.0)
	_prey_velocity = _prey_velocity.lerp(moved / delta, 0.15)
	_last_at = _prey.global_position
	man.mover.stand(delta, man.offset_to(_prey.global_position))
	if not _has_thrown and man.state_time >= _tell:
		_throw()
	elif man.state_time >= _tell + tuning.throw_recovery:
		go_by_awareness()


func _throw() -> void:
	_has_thrown = true
	man.voice(&"humpt_throw")
	var miss := tuning.scatter * man.distance_to(_prey.global_position) / tuning.throw_range.y
	var goal := (
		_prey.global_position + Vector3.UP * 1.0 + _prey_velocity * tuning.throw_lead * _flight
	)
	goal += Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf() * miss
	var blow := DamageInfo.create(tuning.stone_damage, &"humpt", man, tuning.stone_stagger)
	HurledStone.hurl(man.hand(), goal, _flight, blow)
