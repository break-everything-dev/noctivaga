class_name Parting
extends Node3D
## The people who press on to the Road when it stops, and open for him as he runs.
##
## They come in from both sides until there is hardly a gap left, and then the gap runs ahead of
## him like a wave before a boat. Nobody can be touched and nobody can stop him.

const _PERSON := preload("res://assets/models/people/person.res")
const _CLOTH := preload("res://assets/models/people/materials/person.tres")
## How far ahead of him they begin to make way, and how wide the lane is where he runs.
const _SEEN_AT := 17.0
const _LANE := 3.5
## Behind him it closes again within this many metres.
const _CLOSES := 9.0
const _STEP_SPEED := 4.2
## Where they stand before they press in: among the others beside the Road.
const _ASIDE := 7.6

@export var line: Path3D
@export_range(20, 400) var people := 240
@export var seed_number := 11

var player: Player
## Where everybody stands now.
var spots := PackedVector3Array()

var _crowd := MultiMeshInstance3D.new()
var _along := PackedFloat32Array()
var _frames: Array[Transform3D] = []
## Where each wants to stand and where he is now, in metres to the right of the middle.
var _place := PackedFloat32Array()
var _across := PackedFloat32Array()
var _turn := PackedFloat32Array()
var _late := PackedFloat32Array()
var _time := 0.0
var _region: Region


func _ready() -> void:
	set_physics_process(false)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _PERSON
	many.instance_count = people
	_crowd.multimesh = many
	_crowd.material_override = _CLOTH.duplicate()
	_crowd.top_level = true
	_crowd.visible = false
	_crowd.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	add_child(_crowd)


## Between two points on the Road, in metres along it, they begin to press in.
func press_in(from: float, to: float) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed_number
	_region = Region.at(get_tree(), line.to_global(line.curve.sample_baked(from)))
	for index in people:
		var side := -1.0 if index % 2 == 0 else 1.0
		_along.append(lerpf(from, to, (index + random.randf()) / people))
		_frames.append(line.global_transform * line.curve.sample_baked_with_rotation(_along[index]))
		_place.append(side * (0.5 + 5.6 * pow(random.randf(), 1.5)))
		_across.append(side * (_ASIDE + random.randf_range(0.0, 2.0)))
		_turn.append(random.randfn(0.0, 0.3))
		_late.append(random.randf_range(0.0, 1.3))
	spots.resize(people)
	(_crowd.material_override as ShaderMaterial).set_shader_parameter(&"swell", 1.0)
	_crowd.visible = true
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_time += delta
	var here := line.to_local(player.global_position)
	var his_along := line.curve.get_closest_offset(here)
	var frame := line.curve.sample_baked_with_rotation(his_along)
	var his_across := (here - frame.origin).dot(_right(frame))
	for index in people:
		_step(index, his_along, his_across, delta)


func _step(index: int, his_along: float, his_across: float, delta: float) -> void:
	var ahead := _along[index] - his_along
	var wanted := _place[index]
	if _time < _late[index]:
		wanted = _across[index]
	var room := (
		_LANE
		* (
			1.0 - smoothstep(4.0, _SEEN_AT, ahead)
			if ahead > 0.0
			else 1.0 - smoothstep(2.0, _CLOSES, -ahead)
		)
	)
	if room > 0.02:
		var side := signf(_place[index])
		wanted = side * maxf(side * wanted, side * his_across + room)
	var before := _across[index]
	_across[index] = move_toward(before, wanted, _STEP_SPEED * delta)
	var is_moving := absf(_across[index] - before) > 0.002
	var frame := _frames[index]
	var at := frame.origin + _right(frame) * _across[index]
	at.y = maxf(_region.height_at(at), frame.origin.y)
	spots[index] = at
	if is_moving:
		at.y += absf(sin((_time + _late[index]) * 9.0)) * 0.05
	# They look towards the light until he is among them; then they look at him.
	var to := frame.basis.z * -1.0
	var near := 1.0 - smoothstep(5.0, 14.0, absf(ahead))
	to = to.lerp(player.global_position - at, near).slide(Vector3.UP).normalized()
	var turn := Basis(Vector3.UP, atan2(to.x, to.z) + _turn[index] * (1.0 - near))
	_crowd.multimesh.set_instance_transform(index, Transform3D(turn, at))


func _right(frame: Transform3D) -> Vector3:
	return frame.basis.x.slide(Vector3.UP).normalized()
