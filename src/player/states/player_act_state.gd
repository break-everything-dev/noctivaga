class_name PlayerActState
extends PlayerState
## Plays one animation asked for by a chapter and stands still meanwhile.

var _left := 0.0


func enter(message: Dictionary = {}) -> void:
	var animation := message["animation"] as StringName
	player.animator.play(animation)
	_left = player.animator.length_of(animation)


func physics_tick(delta: float) -> void:
	player.locomotion.drive(Vector3.ZERO, tuning.walk_speed, delta)
	_left -= delta
	if _left <= 0.0:
		go(&"Move")
