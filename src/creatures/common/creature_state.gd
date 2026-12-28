class_name CreatureState
extends State
## Shared ground of all creature states.
##
## Every state moves the body in [method physics_tick], every tick, through the creature's mover.
## Decisions belong in [method think], which runs about ten times a second.

@onready var creature := owner as Creature


## [param _passed] is the time since the last thought.
func think(_passed: float) -> void:
	pass


## Travels and returns true, so that a decision can end with [code]return go(...)[/code].
func go(state: StringName, message: Dictionary = {}) -> bool:
	machine.travel(state, message)
	return true
