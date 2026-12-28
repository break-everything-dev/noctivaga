class_name Landmark
extends Marker3D
## A place worth looking at. Put it at the point the eye should rest on, such as the Watcher's
## ear rather than its feet.

const GROUP := &"landmark"

@export var id: StringName = &""
## Metres from which it can be framed.
@export var reach := 4000.0


func _ready() -> void:
	add_to_group(GROUP)
