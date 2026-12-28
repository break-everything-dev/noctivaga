class_name BeatRings
extends RefCounted
## Rings that travel outwards from a beat: broad for a heavy one, a hair for a light one. The same
## rings wherever the Word is beaten.

const LIFE := 1.5

## How far they travel, and where they begin.
var reach := 190.0
var start := 80.0

## Age and weight of each ring still on its way, and where it began.
var _rings := PackedVector2Array()
var _places := PackedVector2Array()


func add(weight: float, place := Vector2.ZERO) -> void:
	_rings.append(Vector2(0.0, weight))
	_places.append(place)


func tick(delta: float) -> void:
	for index in range(_rings.size() - 1, -1, -1):
		_rings[index].x += delta
		if _rings[index].x > LIFE:
			_rings.remove_at(index)
			_places.remove_at(index)


func is_empty() -> bool:
	return _rings.is_empty()


## Draws them around [param origin] plus the place where each began.
func paint(control: Control, origin: Vector2, tint: Color) -> void:
	for index in _rings.size():
		var share := _rings[index].x / LIFE
		var is_heavy := _rings[index].y > 0.7
		var radius := start + reach * (1.0 - pow(1.0 - share, 2.0))
		var width := lerpf(9.0, 3.0, share) if is_heavy else lerpf(2.5, 1.0, share)
		var ink := Color(tint, tint.a * (1.0 - share) * (1.0 - share) * 0.85)
		control.draw_circle(origin + _places[index], radius, ink, false, width, true)
