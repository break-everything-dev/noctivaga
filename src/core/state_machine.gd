class_name StateMachine
extends Node
## Runs exactly one of its child [State]s. States are named by their node names.

signal changed(from: StringName, to: StringName)

@export var initial: State

var current: State


func _ready() -> void:
	for child in get_children():
		if child is State:
			(child as State).machine = self
	# The owner's own _ready runs after its children's, and states need the owner complete.
	if owner != null and not owner.is_node_ready():
		await owner.ready
	if initial != null and current == null:
		travel(initial.name)


func _process(delta: float) -> void:
	if current != null:
		current.tick(delta)


func _physics_process(delta: float) -> void:
	if current != null:
		current.physics_tick(delta)


## Leaves the current state and enters another. Entering the current state again restarts it.
func travel(state_name: StringName, message: Dictionary = {}) -> void:
	var next := get_node_or_null(NodePath(state_name)) as State
	if next == null:
		push_error("%s has no state %s" % [get_path(), state_name])
		return
	var from: StringName = &""
	if current != null:
		from = current.name
		current.exit()
	current = next
	current.enter(message)
	changed.emit(from, state_name)


func is_in(state_name: StringName) -> bool:
	return current != null and current.name == state_name
