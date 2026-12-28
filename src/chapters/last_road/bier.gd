class_name Bier
extends Node3D
## Where she lies on the moving Road, in a white garment sewn with yellow flowers.
##
## It travels along a path by itself, feet first, towards the light. [member rest] is where Naani is
## held. She wears the dress of the first scene. One hand is shut, and lies where all can see it.

@export var line: Path3D
@export var rest: Node3D
@export var naani: Extra
@export var stone: HerStone

## Metres per second along the Road, and how fast that changes.
var speed := 0.0
var wanted_speed := 0.0
var _change := 0.6
var _travelled := 0.0


func _ready() -> void:
	_travelled = line.curve.get_closest_offset(line.to_local(global_position))
	_place()


func _physics_process(delta: float) -> void:
	speed = move_toward(speed, wanted_speed, _change * delta)
	if speed > 0.0:
		_travelled += speed * delta
		_place()
	naani.global_transform = rest.global_transform


## Begins to move, or comes to rest, within [param seconds].
func roll(to_speed: float, seconds: float) -> void:
	wanted_speed = to_speed
	_change = absf(to_speed - speed) / maxf(seconds, 0.01)


## Puts it so many metres along the Road from where it was placed.
func advance(metres: float) -> void:
	_travelled += metres
	_place()
	reset_physics_interpolation()


func _place() -> void:
	var curve := line.curve
	var here := curve.sample_baked(_travelled, true)
	var ahead := curve.sample_baked(_travelled + 1.0, true)
	global_position = line.to_global(here)
	var way := line.global_basis * (ahead - here)
	global_basis = Basis.looking_at(way.normalized(), Vector3.UP)
