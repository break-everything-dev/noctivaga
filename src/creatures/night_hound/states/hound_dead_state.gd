class_name HoundDeadState
extends HoundState
## It lies where it fell, and after a while the ash has it.

const _LIES_FOR := 24.0
const _SINKS_FOR := 4.0


func enter(message: Dictionary = {}) -> void:
	var info := message["info"] as DamageInfo
	hound.mover.land()
	hound.mover.flat_velocity = info.direction * 4.0
	hound.animator.play(&"die", hound.animator.length_of(&"die"), 0.08)
	hound.animator.hold()
	hound.voice(&"hound_die")
	hound.senses.set_physics_process(false)
	Events.awareness_changed.emit(hound, Senses.Awareness.UNAWARE)
	hound.set_solid(false)


func physics_tick(delta: float) -> void:
	hound.mover.stand(delta)
	var sinking := hound.state_time - _LIES_FOR
	if sinking > 0.0:
		hound.animator.lift = -sinking / _SINKS_FOR * 1.2
		if sinking > _SINKS_FOR:
			hound.queue_free()
