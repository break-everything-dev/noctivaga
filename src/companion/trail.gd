class_name Trail
extends Node
## The way he has come, crumb by crumb. Wherever he has walked, she can walk, so this is the way
## that never fails, on any ground and without any map.

const _SPACING := 0.8
const _MOST := 120
## A crumb farther than this from the last means that he was put somewhere else.
const _JUMP := 6.0
const _EYE := 0.9
const _FINE := 14

var _crumbs: Array[Vector3] = []


func follow(where: Vector3) -> void:
	if _crumbs.is_empty():
		_crumbs.append(where)
		return
	var moved := _crumbs[-1].distance_to(where)
	if moved > _JUMP:
		_crumbs.clear()
	if moved > _SPACING:
		_crumbs.append(where)
		if _crumbs.size() > _MOST:
			_crumbs.pop_front()


func clear() -> void:
	_crumbs.clear()


## The crumb nearest to him that she can walk to in a straight line, or
## [constant Vector3.INF] if she sees none.
func next_from(body: CharacterBody3D) -> Vector3:
	var space := body.get_world_3d().direct_space_state
	var from := body.global_position + Vector3.UP * _EYE
	# From the newest backwards: the first that is in sight is the shortest way.
	var index := _crumbs.size() - 1
	while index >= 0:
		var to := _crumbs[index] + Vector3.UP * _EYE
		var query := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)
		if space.intersect_ray(query).is_empty():
			return _crumbs[index]
		# Near him every crumb counts; far back a rough look will do.
		index -= 1 if _crumbs.size() - index < _FINE else 3
	return Vector3.INF


## The crumb about [param distance] metres back along the way from him.
func behind(distance: float) -> Vector3:
	var left := distance
	for index in range(_crumbs.size() - 1, 0, -1):
		left -= _crumbs[index].distance_to(_crumbs[index - 1])
		if left <= 0.0:
			return _crumbs[index - 1]
	return _crumbs[0] if not _crumbs.is_empty() else Vector3.INF
