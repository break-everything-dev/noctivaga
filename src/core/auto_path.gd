class_name AutoPath
extends Node3D
## The way through a chapter, as a chain of [AutoPoint] children in order.
##
## It drives both the guide pulse that a lost player can ask for and the QA autopilot. Because the
## autopilot walks it on every test run, the guide can never quietly go out of date.

const GROUP := &"autopath"


func _ready() -> void:
	add_to_group(GROUP)


func points() -> Array[AutoPoint]:
	var found: Array[AutoPoint] = []
	for child in get_children():
		if child is AutoPoint:
			found.append(child)
	return found


## Index of the point to walk to next from [param position]: the end of the nearest stretch.
func next_index(position_now: Vector3) -> int:
	var chain := points()
	var best := 0
	var best_distance := INF
	for index in range(1, chain.size()):
		var nearest := Geometry3D.get_closest_point_to_segment(
			position_now, chain[index - 1].global_position, chain[index].global_position
		)
		var distance := nearest.distance_to(position_now)
		if distance < best_distance:
			best = index
			best_distance = distance
	return best


## Metres still to go along the path from [param position_now].
func distance_left(position_now: Vector3) -> float:
	var chain := points()
	if chain.is_empty():
		return 0.0
	var index := next_index(position_now)
	var left := position_now.distance_to(chain[index].global_position)
	for next in range(index + 1, chain.size()):
		left += chain[next - 1].global_position.distance_to(chain[next].global_position)
	return left


## Flat direction of the way from [param position_now], or zero at the end.
func direction_from(position_now: Vector3) -> Vector3:
	var chain := points()
	if chain.is_empty():
		return Vector3.ZERO
	var offset := chain[next_index(position_now)].global_position - position_now
	return Vector3(offset.x, 0.0, offset.z).normalized()
