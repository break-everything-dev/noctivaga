class_name Checkpoint
extends Area3D
## A place the journey can be resumed from. The Wanderer appears here facing -Z.
##
## With a collision shape it is reached by walking into it; without one a script calls
## [method reach], as fire-holes do when he sits down.

signal reached(checkpoint: Checkpoint)

const GROUP := &"checkpoint"

@export var id: StringName = &""

var is_reached := false


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = Layers.TRIGGER
	collision_mask = Layers.PLAYER
	body_entered.connect(_on_body_entered)


func reach() -> void:
	if is_reached:
		return
	is_reached = true
	reached.emit(self)


func _on_body_entered(_body: Node3D) -> void:
	reach()
