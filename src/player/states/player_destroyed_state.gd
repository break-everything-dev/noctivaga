class_name PlayerDestroyedState
extends PlayerState
## The end of this attempt. [Game] brings him back to the last checkpoint.


func enter(_message: Dictionary = {}) -> void:
	player.lock(&"destroyed")
	player.diskos.spin(false)
	player.animator.play(&"destroyed")


func physics_tick(delta: float) -> void:
	player.locomotion.drive(Vector3.ZERO, tuning.walk_speed, delta)
