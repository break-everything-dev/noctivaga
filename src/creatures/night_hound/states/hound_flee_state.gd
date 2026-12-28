class_name HoundFleeState
extends HoundState
## The pack is broken. It runs into the dark and does not come back.

var _away := Vector3.FORWARD


func enter(_message: Dictionary = {}) -> void:
	var from := hound.senses.last_known
	var player := hound.wanderer()
	if player != null:
		from = player.global_position
	_away = -hound.offset_to(from).normalized().rotated(Vector3.UP, randf_range(-0.6, 0.6))
	if _away.is_zero_approx():
		_away = hound.mover.forward()
	hound.voice(&"hound_whimper")
	hound.animator.stop_action()
	hound.senses.set_physics_process(false)
	Events.awareness_changed.emit(hound, Senses.Awareness.RETURNING)


func physics_tick(delta: float) -> void:
	var ahead := hound.global_position + _away * 12.0
	hound.mover.travel_to(ahead, tuning.run_speed, delta, false)
	if hound.state_time > tuning.flee_time and not PlayerView.sees(hound, 60.0):
		hound.departed.emit(hound)
		hound.queue_free()
