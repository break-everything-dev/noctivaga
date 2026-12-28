class_name GiantChaseState
extends GiantState
## He has seen something small and walks after it. A man who jogs is faster.

const _CLOSE := 1.3


func enter(_message: Dictionary = {}) -> void:
	giant.animator.stop_action()


func think(_passed: float) -> void:
	if giant.senses.state != Senses.Awareness.HUNTING:
		go_by_awareness()
		return
	var prey := giant.senses.target
	if not is_instance_valid(prey) or not giant.senses.is_target_visible:
		return
	giant.animator.look_at(prey)
	var to_prey := giant.offset_to(prey.global_position)
	var is_facing := giant.mover.forward().angle_to(to_prey) < 0.7
	if to_prey.length() < tuning.swing_reach and is_facing:
		go(&"Swing", {"prey": prey})


func exit() -> void:
	super()
	giant.animator.look_at(null)


func physics_tick(delta: float) -> void:
	var goal := giant.senses.last_known
	giant.watch(goal + Vector3.UP)
	if giant.distance_to(goal) < _CLOSE:
		giant.mover.stand(delta)
	else:
		giant.mover.travel_to(goal, tuning.run_speed, delta, false)
