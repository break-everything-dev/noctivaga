class_name NaaniActState
extends NaaniState
## Plays an animation for a scene and then waits. She comes back to herself when the scene lets
## her go, or by herself once it is over.

var _left := 0.0


func enter(message: Dictionary = {}) -> void:
	naani.set_crouched(false)
	var animation := message["animation"] as StringName
	_left = naani.animator.length_of(animation)
	if is_finite(_left):
		naani.animator.play_then(animation, &"idle")
	else:
		naani.animator.play(animation)


func exit() -> void:
	naani.animator.stop_action()


func physics_tick(delta: float) -> void:
	naani.locomotion.drive(Vector3.ZERO, gait.walk_speed, delta)
	_left -= delta
	var him := naani.him()
	if _left <= 0.0 and him != null and not him.is_locked():
		go(&"Follow")
