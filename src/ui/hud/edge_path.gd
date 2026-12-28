class_name EdgePath
extends RefCounted
## The edge of [ScreenCompass] measured by length, so that marks on it can stand at equal distances.

const _STEPS := 720

var frame := Rect2()
var length := 0.0

var _points := PackedVector2Array()
var _lengths := PackedFloat32Array()


func _init(edge_frame: Rect2) -> void:
	frame = edge_frame
	for step in _STEPS + 1:
		var point := ScreenCompass.edge_point(TAU * step / _STEPS, frame)
		if step > 0:
			length += point.distance_to(_points[-1])
		_points.append(point)
		_lengths.append(length)


## Distance along the edge, clockwise from the top, at which a direction of the compass lies.
func distance_of(turn: float) -> float:
	var step := fposmod(turn, TAU) / TAU * _STEPS
	return lerpf(_lengths[floori(step)], _lengths[mini(floori(step) + 1, _STEPS)], fmod(step, 1.0))


## The point at a distance along the edge.
func at(distance: float) -> Vector2:
	var wrapped := fposmod(distance, length)
	var index := clampi(_lengths.bsearch(wrapped), 1, _STEPS)
	var before := _lengths[index - 1]
	var share := (wrapped - before) / maxf(_lengths[index] - before, 0.0001)
	return _points[index - 1].lerp(_points[index], share)


## Square to the edge, towards the middle of the screen.
func inward(distance: float) -> Vector2:
	return (at(distance + 2.0) - at(distance - 2.0)).normalized().orthogonal() * -1.0
