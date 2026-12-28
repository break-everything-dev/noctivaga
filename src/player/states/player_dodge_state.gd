class_name PlayerDodgeState
extends PlayerState
## The roll: quick off the mark, safe at the start, flowing into a run at the end.

var _time := 0.0
var _direction := Vector3.ZERO


func enter(_message: Dictionary = {}) -> void:
	_time = 0.0
	var wish := player.wish()
	_direction = wish.normalized() if wish.length() > 0.1 else -player.global_basis.z
	player.rotation.y = atan2(-_direction.x, -_direction.z)
	player.stamina.spend(tuning.dodge_stamina)
	player.vigour.hurtbox.make_safe(tuning.dodge_safe_time)
	player.set_stance(Player.Stance.STAND)
	player.animator.play(&"roll", tuning.dodge_time)
	player.footsteps.make_noise(tuning.dodge_noise)
	Audio.sfx(&"dodge", player.global_position)


func physics_tick(delta: float) -> void:
	_time += delta
	var progress := minf(_time / tuning.dodge_time, 1.0)
	player.locomotion.glide(_direction * _speed_at(progress), delta)
	if _time >= tuning.dodge_cancel_time and answer_requests():
		return
	if _time >= tuning.dodge_time:
		go(&"Move")


## Slows evenly from a start speed chosen so that the roll covers exactly its distance.
func _speed_at(progress: float) -> float:
	var start := 2.0 * tuning.dodge_distance / tuning.dodge_time - tuning.dodge_end_speed
	return lerpf(start, tuning.dodge_end_speed, progress)
