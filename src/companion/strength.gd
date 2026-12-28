class_name Strength
extends Node
## How much walking is left in her. She tires on long runs, says so once, and mends by the fire.
## It slows nobody down: it is there to be noticed, not to be managed.

@export var naani: Naani

## From 1 (rested) to 0 (spent).
var ratio := 1.0

var _until_reminder := 0.0


func _physics_process(delta: float) -> void:
	_until_reminder -= delta
	ratio = clampf(ratio + _change() * delta, 0.0, 1.0)
	if ratio < naani.tuning.tired_at and _until_reminder <= 0.0 and naani.is_at_peace():
		if Speech.bark(&"naani_tired", naani):
			_until_reminder = naani.tuning.tired_reminder


func is_tired() -> bool:
	return ratio < naani.tuning.tired_at


func _change() -> float:
	var tuning := naani.tuning
	var speed := naani.locomotion.speed()
	if naani.states.is_in(&"Rest"):
		return tuning.sit_rest
	if speed < 0.3:
		return tuning.stand_rest
	if speed > naani.gait.jog_speed * 1.08:
		return -tuning.run_cost
	return -tuning.jog_cost if speed > naani.gait.walk_speed * 1.1 else -tuning.walk_cost
