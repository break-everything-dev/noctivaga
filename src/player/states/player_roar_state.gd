class_name PlayerRoarState
extends PlayerState
## Gathers the Diskos's voice and lets it go. Dodging breaks it off before the charge is spent.

var _time := 0.0
var _has_roared := false


func enter(_message: Dictionary = {}) -> void:
	_time = 0.0
	_has_roared = false
	player.animator.play(&"roar_charge", player.diskos.tuning.roar_gather)
	player.diskos.gather()


func exit() -> void:
	player.diskos.break_off()


func physics_tick(delta: float) -> void:
	_time += delta
	var roar := player.diskos.tuning
	player.locomotion.drive(Vector3.ZERO, tuning.walk_speed, delta)
	player.locomotion.face(player.wish(), delta, 0.6)
	if not _has_roared:
		if player.input.has_recent(&"dodge") and can_dodge():
			player.input.take(&"dodge")
			go(&"Dodge")
		elif _time >= roar.roar_gather:
			_has_roared = true
			player.diskos.roar()
			player.animator.play(&"roar", roar.roar_recovery)
	elif _time >= roar.roar_gather + roar.roar_recovery:
		go(&"Move")
