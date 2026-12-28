class_name Reach
extends Node
## Finds the one thing in front of him that he could use.

const _INTERVAL := 0.1
const _RADIUS := 1.9
## Things behind his back do not count.
const _LEAST_FACING := -0.2

var current: Interactable

var _until_look := 0.0
var _sphere := SphereShape3D.new()

@onready var _player := owner as Player


func _ready() -> void:
	_sphere.radius = _RADIUS


func _physics_process(delta: float) -> void:
	_until_look -= delta
	if _until_look > 0.0:
		return
	_until_look = _INTERVAL
	var found := null if _player.is_locked() else _find()
	if found != current:
		current = found
		Events.interactable_focused.emit(current)


func _find() -> Interactable:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _sphere
	query.transform = Transform3D(Basis.IDENTITY, _player.global_position + Vector3.UP)
	query.collision_mask = Layers.INTERACTABLE
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var best: Interactable = null
	var best_score := -INF
	for overlap in _player.get_world_3d().direct_space_state.intersect_shape(query):
		var target := overlap["collider"] as Interactable
		if target == null or not target.enabled:
			continue
		var offset := (target.global_position - _player.global_position) * Vector3(1.0, 0.0, 1.0)
		var facing := offset.normalized().dot(-_player.global_basis.z)
		var score := facing - offset.length() * 0.4
		if facing > _LEAST_FACING and score > best_score:
			best = target
			best_score = score
	return best
