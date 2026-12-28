class_name CreatureErrand
extends Node
## Sends a creature along a way of its own, stop by stop, for as long as nothing disturbs it.
##
## As soon as it notices something, its own mind takes over; when it has calmed down it goes on
## with its errand. Make this a child of the [Path3D] it should follow.

signal finished

const _RETRY := 0.5

@export var creature: Creature
## Metres per second; 0 for its own walking speed.
@export var speed := 0.0
## Seconds it stands and smells the air at each point of the path.
@export var pause := Vector2(0.0, 0.0)
@export var animation_at_stops: StringName = &"sniff"
## Starts over at the first point instead of ending.
@export var goes_round := false
## Set out by itself. Otherwise call [method set_out].
@export var is_eager := true
## Disturbed by this much: from [constant Senses.Awareness.SEEKING] by default.
@export var lets_go_at := Senses.Awareness.SEEKING

var _path: Path3D
var _next := 0
var _is_out := false
var _is_walking := false
var _rests_for := 0.0


func _ready() -> void:
	_path = get_parent() as Path3D
	_is_out = is_eager


func set_out() -> void:
	_is_out = true


## Ends it wherever it is; the creature stays there with its own mind.
func stop() -> void:
	_is_out = false
	_let_go()


func _physics_process(delta: float) -> void:
	if not _is_out or creature == null or creature.is_dormant():
		return
	if not creature.is_alive() or creature.senses.state >= lets_go_at:
		_let_go()
		_rests_for = _RETRY
		return
	_rests_for -= delta
	if _is_walking or _rests_for > 0.0 or not _is_idle():
		return
	_walk_on()


func _walk_on() -> void:
	var stops := _path.curve.point_count
	if _next >= stops:
		if not goes_round:
			_is_out = false
			finished.emit()
			return
		_next = 0
	_is_walking = true
	var point := _path.to_global(_path.curve.get_point_position(_next))
	await creature.walk_to(point, speed if speed > 0.0 else -1.0)
	if not is_inside_tree():
		return
	_is_walking = false
	if creature.distance_to(point) > 3.0:
		return  # it was called away, and will try this stop again
	_next += 1
	_rests_for = randf_range(pause.x, pause.y)
	if _rests_for > 0.8 and creature.senses.state < lets_go_at:
		creature.animator.play(animation_at_stops, 0.0, 0.3)


## Only a creature whose mind is at rest may be sent on.
func _is_idle() -> bool:
	return creature.states.current == creature.states.initial


func _let_go() -> void:
	if _is_walking:
		_is_walking = false
		creature.release()
