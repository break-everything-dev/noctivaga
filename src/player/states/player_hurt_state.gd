class_name PlayerHurtState
extends PlayerState
## Reeling from a blow: pushed back, then quickly in control again.

const _PUSH := 4.5

var _time := 0.0
var _direction := Vector3.ZERO


func enter(message: Dictionary = {}) -> void:
	var info := message["info"] as DamageInfo
	_time = 0.0
	_direction = info.direction
	player.animator.play(&"hurt", tuning.hurt_time)


func physics_tick(delta: float) -> void:
	_time += delta
	var left := 1.0 - minf(_time / tuning.hurt_time, 1.0)
	player.locomotion.glide(_direction * _PUSH * left * left, delta)
	# He can always roll away in the second half; being hit twice while helpless is unfair.
	if _time >= tuning.hurt_time * 0.5 and player.input.has_recent(&"dodge") and can_dodge():
		player.input.take(&"dodge")
		go(&"Dodge")
	elif _time >= tuning.hurt_time:
		go(&"Move")
