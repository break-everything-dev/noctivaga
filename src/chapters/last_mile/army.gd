class_name Army
extends Node3D
## Those who come out to meet him: two columns of men with lights, one on either side of the way.
##
## They march outwards as he comes in, and give way around him. Nobody touches him.

const _PERSON := preload("res://assets/models/people/person.res")
const _TALL := 1.85
const _SPEED := 1.7
const _STEP_RATE := 1.85
## Metres within which they draw aside, and how far.
const _RESPECT := 7.0
const _ASIDE := 1.9

## The same way that he walks; they walk it the other way round.
@export var line: Path3D
@export var region: Region
@export var goes_out_backwards := false
@export_range(20, 600) var men := 260
@export var file_gap := Vector2(2.9, 1.35)
@export var rank_gap := 1.9
@export var files := 3
@export var cloth: Material
@export var light: Material

var player: Player

var _bodies := MultiMeshInstance3D.new()
var _lights := MultiMeshInstance3D.new()
var _marched := 0.0
var _seeds := PackedFloat32Array()
var _is_marching := false


func _ready() -> void:
	set_physics_process(false)
	visible = false
	for index in men:
		_seeds.append(randf())
	_fill(_bodies, _PERSON, cloth)
	var bead := SphereMesh.new()
	bead.radius = 0.045
	bead.height = 0.09
	bead.radial_segments = 6
	bead.rings = 3
	_fill(_lights, bead, light)


## The first of them stands [param from] metres along the line; the others wait behind him.
func set_out(from: float) -> void:
	_marched = from
	_is_marching = true
	visible = true
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_marched += _SPEED * delta
	var tall := _TALL / _PERSON.get_aabb().size.y
	var time := Time.get_ticks_msec() * 0.001
	for index in men:
		var side := -1.0 if index % 2 == 0 else 1.0
		var pair := index / 2
		var chance := _seeds[index]
		var along := _marched - (pair / files) * rank_gap - chance * 0.35
		var out := file_gap.x + (pair % files) * file_gap.y + chance * 0.3
		var spot := _spot(along, side, out)
		var bob := absf(sin((time * _STEP_RATE + chance) * PI)) * 0.045
		var body := spot.translated(Vector3.UP * bob).scaled_local(Vector3.ONE * tall)
		_bodies.multimesh.set_instance_transform(index, body)
		_lights.multimesh.set_instance_transform(
			index, spot.translated_local(Vector3(0.34, 1.95 + bob, -0.18))
		)


## Where a man stands who is so far along, on this side, so far from the middle.
func _spot(along: float, side: float, out: float) -> Transform3D:
	var curve := line.curve
	var length := curve.get_baked_length()
	var here := _on_line(along, length)
	var ahead := _on_line(along + 1.0, length)
	var way := (ahead - here) * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() if way.length() > 0.01 else Vector3.FORWARD
	var right := way.cross(Vector3.UP)
	var place := here + right * side * out
	if player != null:
		var near := place.distance_to(player.global_position) / _RESPECT
		place += right * side * _ASIDE * exp(-near * near)
	place.y = region.height_at(place) if region.contains(place) else here.y
	return Transform3D(Basis.looking_at(way, Vector3.UP), place)


func _on_line(along: float, length: float) -> Vector3:
	var offset := length - along if goes_out_backwards else along
	return line.to_global(line.curve.sample_baked(clampf(offset, 0.0, length), true))


func _fill(holder: MultiMeshInstance3D, mesh: Mesh, material: Material) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = men
	holder.multimesh = many
	holder.material_override = material
	holder.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	add_child(holder)
