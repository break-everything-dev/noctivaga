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
	_lay_her_hair_under.call_deferred()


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


## Standing up, her hair falls to her waist; lying, its ends would come through the cloth.
func _lay_her_hair_under() -> void:
	var bones := naani.skeleton()
	if bones == null:
		return
	for index in bones.get_bone_count():
		var title := bones.get_bone_name(index)
		if title.begins_with("cloak_hair") and title.ends_with("_3"):
			bones.set_bone_pose_scale(index, Vector3.ONE * 0.1)


func _place() -> void:
	var curve := line.curve
	var here := curve.sample_baked(_travelled, true)
	var ahead := curve.sample_baked(_travelled + 1.0, true)
	global_position = line.to_global(here)
	var way := line.global_basis * (ahead - here)
	global_basis = Basis.looking_at(way.normalized(), Vector3.UP)
