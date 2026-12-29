class_name Perceptible
extends Node3D
## Marks someone whom the creatures of the Land can notice. Place it at chest height.
##
## It keeps [Senses] free of any knowledge about the player or the companion.

const GROUP := &"perceptible"

## Who is noticed. Creatures go after this node.
@export var body: Node3D

## Metres per second from which it counts as running. Running draws the eye.
@export var running_from := 5.0

## 1 standing, less when crouched or behind something low.
var profile := 1.0


func _ready() -> void:
	add_to_group(GROUP)


## How lit it is, from 0 to 1.
func exposure() -> float:
	return LightField.exposure_at(global_position)


func is_running() -> bool:
	return speed() > running_from


func velocity() -> Vector3:
	var mover := body as CharacterBody3D
	return mover.velocity if mover != null else Vector3.ZERO


## Metres per second.
func speed() -> float:
	return velocity().length()
