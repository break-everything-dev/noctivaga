class_name HumptDownState
extends HumptState
## Fallen. The others may come for him and drag him off into the dark; if nobody does, he dies
## where he lies.

const _SINKS_FOR := 4.0
## Where he hangs from his bearer's hands, in metres.
const _TOW := 1.25

var _is_dead := false


func enter(message: Dictionary = {}) -> void:
	var info := message["info"] as DamageInfo
	_is_dead = false
	man.mover.flat_velocity = info.direction * 3.0
	man.animator.play(&"die", 0.0, 0.08)
	man.animator.hold()
	man.voice(&"humpt_fall")
	man.senses.set_physics_process(false)
	Events.awareness_changed.emit(man, Senses.Awareness.UNAWARE)
	man.set_solid(false)


func physics_tick(delta: float) -> void:
	if is_instance_valid(man.bearer) and man.bearer.states.is_in(&"Drag"):
		_be_dragged(delta)
		return
	man.mover.stand(delta)
	if man.state_time > tuning.bleeds_for:
		_sink(man.state_time - tuning.bleeds_for)


func _be_dragged(delta: float) -> void:
	var bearer := man.bearer
	var place := bearer.global_position + bearer.mover.forward() * _TOW
	var offset := man.offset_to(place)
	if not (bearer.states.current as HumptDragState).has_hold:
		man.mover.stand(delta)
		return
	man.mover.sidle(offset * 6.0, bearer.mover.forward(), delta)


func _sink(seconds: float) -> void:
	man.animator.lift = -seconds / _SINKS_FOR
	if seconds > _SINKS_FOR and not _is_dead:
		_is_dead = true
		man.departed.emit(man)
		man.queue_free()
