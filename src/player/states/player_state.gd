class_name PlayerState
extends State
## Shared ground of all the Wanderer's states.

@onready var player := owner as Player
@onready var tuning := player.tuning


## Starts whatever the player asked for a moment ago, if it is possible now. Returns true if that
## led to another state.
func answer_requests() -> bool:
	if player.input.take(&"dodge") and can_dodge():
		return go(&"Dodge")
	if player.input.take(&"strike"):
		return go(&"Strike")
	return false


func can_dodge() -> bool:
	return not player.bond.is_carrying() and player.locomotion.is_grounded()


func go(state: StringName, message: Dictionary = {}) -> bool:
	machine.travel(state, message)
	return true


## Falls if the ground has been gone for longer than the coyote time.
func check_fall() -> bool:
	return go(&"Fall") if not player.locomotion.is_grounded() else false
