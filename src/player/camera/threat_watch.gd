class_name ThreatWatch
extends Node
## Remembers what is hunting the Wanderer, so that the camera can keep it in the picture.

## Seconds an announced attack outweighs everything else.
const _TELL_WEIGHT_TIME := 1.2
const _TELL_BONUS := 8.0

var _hunters: Dictionary[Node3D, bool] = {}
var _attacker: Node3D
var _attacker_left := 0.0


func _ready() -> void:
	Events.awareness_changed.connect(_on_awareness_changed)
	Events.attack_telegraphed.connect(_on_attack_telegraphed)


func _process(delta: float) -> void:
	_attacker_left -= delta


## The hunter to look at from [param from]: whoever is about to strike, else the nearest.
func most_urgent(from: Vector3, reach: float) -> Node3D:
	var best: Node3D = null
	var best_score := reach
	for hunter: Node3D in _hunters.keys():
		if not is_instance_valid(hunter) or not hunter.is_inside_tree():
			_hunters.erase(hunter)
			continue
		var score := hunter.global_position.distance_to(from)
		if score >= reach:
			continue
		if hunter == _attacker and _attacker_left > 0.0:
			score -= _TELL_BONUS
		if score < best_score:
			best = hunter
			best_score = score
	return best


func hunter_count() -> int:
	return _hunters.size()


func _on_awareness_changed(creature: Node3D, state: Senses.Awareness) -> void:
	if state == Senses.Awareness.HUNTING:
		_hunters[creature] = true
	else:
		_hunters.erase(creature)


func _on_attack_telegraphed(creature: Node3D, seconds: float) -> void:
	_hunters[creature] = true
	_attacker = creature
	_attacker_left = seconds + _TELL_WEIGHT_TIME
