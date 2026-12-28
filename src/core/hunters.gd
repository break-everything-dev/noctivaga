class_name Hunters
extends Node
## Keeps the list of creatures that are hunting right now. Put one wherever that matters: the
## camera, the autopilot, his remarks, the music.

signal hunt_began
signal hunt_ended

## Seconds for which an announced attack outweighs mere nearness.
const _TELL_WEIGHT_TIME := 1.2

var _hunting: Array[Node3D] = []
var _attacker: Node3D
var _attacker_left := 0.0


func _ready() -> void:
	Events.awareness_changed.connect(_on_awareness_changed)
	Events.attack_telegraphed.connect(_on_attack_telegraphed)


func _physics_process(delta: float) -> void:
	_attacker_left -= delta


func is_any() -> bool:
	return not _hunting.is_empty()


## Hunters within [param reach] metres of [param from], nearest first.
func near(from: Vector3, reach: float) -> Array[Node3D]:
	var found := _hunting.filter(
		func(who: Node3D) -> bool: return who.global_position.distance_to(from) < reach
	)
	found.sort_custom(
		func(a: Node3D, b: Node3D) -> bool:
			return (
				a.global_position.distance_squared_to(from)
				< b.global_position.distance_squared_to(from)
			)
	)
	return found


## The one to watch: whoever has just announced an attack, else the nearest. Null if none.
func most_urgent(from: Vector3, reach: float) -> Node3D:
	var candidates := near(from, reach)
	if _attacker_left > 0.0 and _attacker in candidates:
		return _attacker
	return candidates[0] if not candidates.is_empty() else null


func _on_awareness_changed(creature: Node3D, state: Senses.Awareness) -> void:
	if state == Senses.Awareness.HUNTING:
		_add(creature)
	else:
		_remove(creature)


func _on_attack_telegraphed(creature: Node3D, seconds: float) -> void:
	_add(creature)
	_attacker = creature
	_attacker_left = seconds + _TELL_WEIGHT_TIME


func _add(creature: Node3D) -> void:
	if creature in _hunting:
		return
	_hunting.append(creature)
	creature.tree_exiting.connect(_remove.bind(creature), CONNECT_ONE_SHOT)
	if _hunting.size() == 1:
		hunt_began.emit()


func _remove(creature: Node3D) -> void:
	if creature not in _hunting:
		return
	_hunting.erase(creature)
	if creature.tree_exiting.is_connected(_remove.bind(creature)):
		creature.tree_exiting.disconnect(_remove.bind(creature))
	if _attacker == creature:
		_attacker = null
	if _hunting.is_empty():
		hunt_ended.emit()
