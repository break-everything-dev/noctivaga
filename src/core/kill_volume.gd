class_name KillVolume
extends Area3D
## A place nobody comes back from: a pit, an abyss, the House's threshold.

## Names the text shown before the retry: [code]destroyed.<cause>[/code] in data/text.
@export var cause: StringName = &"fall"


func _ready() -> void:
	collision_layer = Layers.TRIGGER
	collision_mask = Layers.PLAYER | Layers.THROWN
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is Stone:
		(body as Stone).lose()
	else:
		Game.destroyed(cause)
