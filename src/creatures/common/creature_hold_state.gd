class_name CreatureHoldState
extends CreatureState
## It has caught someone and stands over them, worrying and dragging a little. It lets go when it
## is struck, whatever strikes it.

const _REACH := 1.25
const _WORRY_EVERY := Vector2(1.6, 3.0)

## Shown again and again while it holds on, and its sound.
@export var animation: StringName = &"bite"
@export var sound: StringName = &""

var _victim: Node3D
var _until_worry := 0.0


func enter(message: Dictionary = {}) -> void:
	_victim = message["victim"] as Node3D
	_until_worry = 0.3
	creature.quarry = _victim
	creature.animator.look_at(_victim)


func exit() -> void:
	creature.quarry = null
	creature.animator.look_at(null)
	creature.animator.stop_action()


func physics_tick(delta: float) -> void:
	if not is_instance_valid(_victim):
		creature.release_hold()
		return
	var to_victim := creature.offset_to(_victim.global_position)
	if to_victim.length() > _REACH:
		creature.mover.sidle(to_victim * 2.5, to_victim, delta)
	else:
		creature.mover.stand(delta, to_victim)
	_until_worry -= delta
	if _until_worry <= 0.0:
		_until_worry = randf_range(_WORRY_EVERY.x, _WORRY_EVERY.y)
		creature.animator.play(animation)
		creature.voice(sound)
