class_name CallTrack
extends RefCounted
## What has been heard of one call so far. It only records; it does not judge.

## Seconds that one turn of the dial takes, the same as the length of the Word.
const TURN := 3.6
## Seconds a finished figure stays readable before it fades.
const _LINGER := 4.2
const _FADE := 1.0

var place := Vector3.ZERO
## A voice without a beat.
var is_mute := false
var age := 0.0
## Time of each beat since the call began, and its weight.
var beats := PackedVector2Array()
## Beats that are still travelling outwards: age and weight.
var rings := PackedVector2Array()
## Where it is drawn; it follows its place without jumping.
var shown_at := Vector2.INF
var shown_outward := Vector2.ZERO


func beat(weight: float) -> void:
	beats.append(Vector2(age, weight))
	rings.append(Vector2(0.0, weight))


func tick(delta: float, ring_life: float) -> void:
	age += delta
	for index in range(rings.size() - 1, -1, -1):
		rings[index].x += delta
		if rings[index].x > ring_life:
			rings.remove_at(index)


func opacity() -> float:
	return clampf(age / 0.2, 0.0, 1.0) * clampf((TURN + _LINGER - age) / _FADE, 0.0, 1.0)


func is_over() -> bool:
	return age >= TURN + _LINGER and rings.is_empty()


## How much of the dial has been swept, from 0 to 1.
func sweep() -> float:
	return minf(age / TURN, 1.0)
