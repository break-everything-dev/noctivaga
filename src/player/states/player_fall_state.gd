class_name PlayerFallState
extends PlayerState
## In the air. Short drops land in a run; long ones hurt.

const _SOFT_LANDING := 1.2
const _LANDING_TIME := 0.28

var _landed_for := -1.0


func enter(_message: Dictionary = {}) -> void:
	_landed_for = -1.0
	player.animator.play(&"fall")


func physics_tick(delta: float) -> void:
	if _landed_for >= 0.0:
		_landed_for += delta
		player.locomotion.drive(player.wish() * 0.4, tuning.walk_speed, delta)
		if _landed_for >= _LANDING_TIME:
			go(&"Move")
		return
	var height := player.locomotion.fall_height()
	player.locomotion.drift(player.wish(), delta)
	if player.is_on_floor():
		_land(height)


func _land(height: float) -> void:
	if height < _SOFT_LANDING:
		go(&"Move")
		return
	_landed_for = 0.0
	player.animator.play(&"jump_down", _LANDING_TIME)
	player.footsteps.make_noise(tuning.land_noise)
	Audio.sfx(&"land", player.global_position)
	Events.camera_shaken.emit(clampf(height * 0.05, 0.05, 0.4), player.global_position)
	if height > tuning.safe_fall:
		var harm := (height - tuning.safe_fall) * tuning.fall_damage_per_metre
		player.vigour.hurtbox.receive(DamageInfo.create(harm, &"fall"))
