class_name Bier
extends Node3D
## Where she lies on the moving Road, in a white garment sewn with yellow flowers.
##
## It travels along a path by itself, feet first, towards the light. [member rest] is where Naani is
## held; she only breathes when the story says so.

@export var line: Path3D
@export var rest: Node3D
@export var naani: Naani
@export var stone: HerStone

## Metres per second along the Road, and how fast that changes.
var speed := 0.0
var wanted_speed := 0.0
var _change := 0.6
var _travelled := 0.0


func _ready() -> void:
	_travelled = line.curve.get_closest_offset(line.to_local(global_position))
	_place()
	_lay_her_down.call_deferred()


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


## She is an actor here and nothing else: no feet, no ears, no mind of her own.
func _lay_her_down() -> void:
	naani.remove_from_group(Bond.COMPANION_GROUP)
	naani.collision_layer = 0
	naani.collision_mask = 0
	naani.play_animation(&"lie")
	for part: Node in [naani.states, naani.ears, naani.aid, naani.life, naani.locomotion]:
		part.process_mode = PROCESS_MODE_DISABLED
	naani.set_physics_process(false)


func _place() -> void:
	var curve := line.curve
	var here := curve.sample_baked(_travelled, true)
	var ahead := curve.sample_baked(_travelled + 1.0, true)
	global_position = line.to_global(here)
	var way := line.global_basis * (ahead - here)
	global_basis = Basis.looking_at(way.normalized(), Vector3.UP)
