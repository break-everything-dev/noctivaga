class_name NaaniLieState
extends NaaniState
## She has fallen, or been laid down. She does not get up by herself.


func enter(message: Dictionary = {}) -> void:
	naani.look_at_something(null)
	naani.set_crouched(false)
	if message.get("laid_down", false):
		naani.animator.play(&"lie")
	else:
		naani.animator.play_then(&"collapse", &"lie")
		Audio.sfx(&"naani_falls", naani)


func physics_tick(delta: float) -> void:
	naani.locomotion.drive(Vector3.ZERO, gait.walk_speed, delta)
