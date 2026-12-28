class_name CreatureSteps
extends Node
## Footfalls of a creature, timed by the ground it covers.

signal stepped

@export var creature: Creature

var _travelled := 0.0


func _physics_process(delta: float) -> void:
	var speed := creature.mover.speed()
	if speed < 0.3 or creature.mover.is_flying:
		return
	_travelled += speed * delta
	var tuning := creature.tuning
	var hurry := inverse_lerp(tuning.walk_speed, tuning.run_speed, speed)
	var stride := lerpf(tuning.stride_walk, tuning.stride_run, clampf(hurry, 0.0, 1.0))
	if _travelled < stride:
		return
	_travelled = 0.0
	if tuning.step_sound != &"":
		var softness := lerpf(-9.0, 0.0, clampf(hurry, 0.0, 1.0))
		Audio.sfx(tuning.step_sound, creature.global_position, softness)
	stepped.emit()
