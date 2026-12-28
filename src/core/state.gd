class_name State
extends Node
## One way of behaving. Add it as a child of a [StateMachine] and override what you need.

## Set by the machine before anything else runs.
var machine: StateMachine


## [param _message] carries whatever the previous state wants to hand over.
func enter(_message: Dictionary = {}) -> void:
	pass


func exit() -> void:
	pass


## Every rendered frame.
func tick(_delta: float) -> void:
	pass


## Every physics tick.
func physics_tick(_delta: float) -> void:
	pass
