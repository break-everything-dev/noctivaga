class_name PlayerActState
extends PlayerState
## Plays one animation asked for by a chapter and stands still meanwhile. One that loops, such as
## kneeling, is kept up for as long as the scene holds him, and after it until he moves.

const _WANTS_UP := 0.2

var _left := 0.0


func enter(message: Dictionary = {}) -> void:
	var animation := message["animation"] as StringName
	player.animator.play(animation)
	_left = INF if player.animator.is_looping(animation) else player.animator.length_of(animation)


func physics_tick(delta: float) -> void:
	player.locomotion.drive(Vector3.ZERO, tuning.walk_speed, delta)
	_left -= delta
	var gets_up := not player.is_locked() and player.wish().length() > _WANTS_UP
	if _left <= 0.0 or (is_inf(_left) and gets_up):
		go(&"Move")
