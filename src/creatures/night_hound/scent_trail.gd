class_name ScentTrail
extends RefCounted
## The sounds a hound remembers, in the order it heard them: enough to tell where the prey was and
## which way it was going.

const _MOST := 8
## Sounds closer together than this are one place.
const _SAME_PLACE := 1.5

var memory := 20.0

var _places: Array[Vector3] = []
var _times: Array[float] = []
var _clock := 0.0


func advance(delta: float) -> void:
	_clock += delta
	while not _times.is_empty() and _clock - _times[0] > memory:
		_times.pop_front()
		_places.pop_front()


func note(at: Vector3) -> void:
	if not _places.is_empty() and _places[-1].distance_to(at) < _SAME_PLACE:
		_times[-1] = _clock
		return
	_places.append(at)
	_times.append(_clock)
	if _places.size() > _MOST:
		_places.pop_front()
		_times.pop_front()


func is_cold() -> bool:
	return _places.is_empty()


func newest() -> Vector3:
	return _places[-1]


## The way the sounds were going, flat and normalised, or zero if there were too few.
func direction() -> Vector3:
	if _places.size() < 2:
		return Vector3.ZERO
	var from := _places[maxi(_places.size() - 4, 0)]
	return ((_places[-1] - from) * Vector3(1.0, 0.0, 1.0)).normalized()


func clear() -> void:
	_places.clear()
	_times.clear()
