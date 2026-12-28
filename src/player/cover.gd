class_name Cover
extends Node
## Moss hides a crouching man. Asks the land ten times a second how deep in the bushes he is and
## makes him that much harder to see.

const _INTERVAL := 0.1
## Share of him that still shows in the middle of a bush.
const _LEAST := 0.12

## From 0 in the open to 1 deep in the moss. Always 0 while he stands.
var depth := 0.0

var _until_look := 0.0

@onready var _player := owner as Player
@onready var _perceptible: Perceptible = %Perceptible


func _physics_process(delta: float) -> void:
	_until_look -= delta
	if _until_look > 0.0:
		return
	_until_look = _INTERVAL
	depth = 0.0
	var is_low := _player.stance == Player.Stance.CROUCH
	if is_low:
		var region := Region.at(get_tree(), _player.global_position)
		if region != null:
			depth = region.cover_at(_player.global_position)
	var base := _player.tuning.crouch_profile if is_low else 1.0
	_perceptible.profile = base * lerpf(1.0, _LEAST, depth)
