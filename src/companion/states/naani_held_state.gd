class_name NaaniHeldState
extends NaaniState
## Caught. She fights it and calls for him; he has a good while to come. Whatever happens, she is
## never lost to bad luck: striking the thing once, or driving it off, is enough.

const _CALL_EVERY := 3.4

var _captor: Creature
var _left := 0.0
var _until_call := 0.0


func enter(message: Dictionary = {}) -> void:
	_captor = message["captor"] as Creature
	# Gentler difficulties make blows lighter; they give more time here in the same measure.
	_left = tuning.grace * Balance.tell_time()
	_until_call = 0.4
	naani.set_crouched(false)
	naani.animator.play(&"cower")
	Audio.sfx(&"naani_cry", naani)
	naani.seized.emit(_captor, _left)
	_captor.call(&"hold", naani)


func exit() -> void:
	naani.animator.stop_action()
	naani.be_safe_for(tuning.caught_rest)
	naani.freed.emit()


func physics_tick(delta: float) -> void:
	_left -= delta
	naani.locomotion.drive(Vector3.ZERO, gait.walk_speed, delta)
	if not is_instance_valid(_captor) or not _captor.states.is_in(&"Hold"):
		_break_free()
		return
	naani.locomotion.face(naani.flat_to(_captor.global_position), delta)
	naani.animator.move(naani.locomotion.flat_velocity, &"stand")
	_until_call -= delta
	if _until_call <= 0.0:
		_until_call = _CALL_EVERY
		Audio.sfx(&"naani_struggle", naani)
	if _left <= 0.0:
		_give_out()


func _break_free() -> void:
	var from := _captor if is_instance_valid(_captor) else null
	naani.be_safe_for(tuning.caught_rest)
	if from != null:
		go(&"Evade", {"from": from})
	else:
		go(&"Follow")


## Time is up. On the gentlest difficulty and with the assist she gets away by herself.
func _give_out() -> void:
	if Balance.damage_taken() < 0.5:
		_captor.release_hold()
	else:
		Game.destroyed(_captor.destroys_as)
		_left = INF
