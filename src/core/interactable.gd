class_name Interactable
extends Area3D
## Something the Wanderer can use when he stands before it. Give it a collision shape that marks
## where he has to stand.

signal used(by: Node3D)

## Text id of the prompt, for example [code]&"prompt.open"[/code].
@export var prompt_id: StringName = &""
## Seconds the button must be held; 0 for a single press.
@export var hold_seconds := 0.0
## Turns itself off after use.
@export var once := false
@export var enabled := true:
	set(value):
		enabled = value
		if is_node_ready():
			collision_layer = Layers.INTERACTABLE if enabled else 0


func _ready() -> void:
	collision_layer = Layers.INTERACTABLE if enabled else 0
	collision_mask = 0
	monitoring = false


func use(by: Node3D) -> void:
	if not enabled:
		return
	if once:
		enabled = false
	used.emit(by)
