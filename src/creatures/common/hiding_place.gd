class_name HidingPlace
extends RefCounted
## Finds a spot near a creature that somebody's eyes cannot reach.

const _DIRECTIONS := 8
const _RINGS: PackedFloat32Array = [2.5, 6.0]
const _HEIGHT := 1.1
## Metres it would rather keep from the eyes that look for it.
const _LEAST_DISTANCE := 6.0


## Returns the nearest hidden spot, or [constant Vector3.INF] if there is none.
static func near(creature: Creature, eyes: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_cost := INF
	var turn := randf() * TAU
	for ring in _RINGS:
		for index in _DIRECTIONS:
			var out := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * index / _DIRECTIONS)
			var spot := creature.global_position + out * ring
			var cost := ring + maxf(_LEAST_DISTANCE - spot.distance_to(eyes), 0.0) * 3.0
			if cost < best_cost and _is_hidden(creature, spot, eyes):
				best = spot
				best_cost = cost
		if best_cost < INF:
			break
	return best


static func _is_hidden(creature: Creature, spot: Vector3, eyes: Vector3) -> bool:
	var space := creature.get_world_3d().direct_space_state
	var target := spot + Vector3.UP * _HEIGHT
	var sight := PhysicsRayQueryParameters3D.create(eyes, target, Layers.WORLD)
	if space.intersect_ray(sight).is_empty():
		return false
	# And there has to be a way to it, or it would push its face against the wall.
	var from := creature.global_position + Vector3.UP * _HEIGHT
	var way := PhysicsRayQueryParameters3D.create(from, target, Layers.WORLD)
	return space.intersect_ray(way).is_empty()
