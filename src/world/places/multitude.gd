class_name Multitude
extends Node3D
## Countless people along a road, each with a small light. Built when the scene starts, so a
## hundred thousand of them weigh nothing in the repository.
##
## They stand in a band on both sides of [member line], thickly near it and thinning up the
## hills. [member swell] lifts them and their lights with the singing; [member lamps] puts the
## lights out, a few at a time.

const NEAR_MESH := "res://assets/models/people/person.res"
const FAR_MESH := "res://assets/models/people/person_far.res"

## The road they line. Its points should lie on the ground.
@export var line: Path3D
## Where they stand, in metres from the line.
@export var nearest := 3.5
@export var farthest := 140.0
## People within this many metres of the line have arms and heads.
@export var detailed := 16.0
@export var count := 30000
@export var seed_number := 4
## Metres between the pools of warm light that the near lamps make together on the road; 0 for none.
@export var pools_every := 13.0
@export_range(0.0, 1.0) var swell := 0.0:
	set(value):
		swell = value
		_shade(&"swell", value)
@export_range(0.0, 1.0) var lamps := 1.0:
	set(value):
		lamps = value
		_shade(&"lamps", value)

## Where the wave of lifted lights is, and beyond which place it leaves nobody behind: metres on
## the z axis. It runs towards -z.
var crest := 100000.0:
	set(value):
		crest = value
		_shade(&"crest", value)
var nobody_beyond := -100000.0:
	set(value):
		nobody_beyond = value
		_shade(&"nobody_beyond", value)

var _material: ShaderMaterial


func _ready() -> void:
	if line == null:
		push_warning("%s has no line to stand along" % name)
		return
	_material = (load("res://assets/models/people/materials/person.tres") as Material).duplicate()
	var share := WorldQuality.current().scatter_density
	var random := RandomNumberGenerator.new()
	random.seed = seed_number
	var close: Array[Transform3D] = []
	var away: Array[Transform3D] = []
	var length := line.curve.get_baked_length()
	var region := Region.at(get_tree(), line.to_global(line.curve.sample_baked(length * 0.5)))
	for i in roundi(count * lerpf(0.5, 1.0, share)):
		# Square of a random number: the crowd is thickest where the road is.
		var off := nearest + (farthest - nearest) * pow(random.randf(), 1.9)
		var at := _place(random, length, off, region)
		(close if off < detailed else away).append(at)
	_field(NEAR_MESH, close)
	_field(FAR_MESH, away)
	_pools(length, region)
	swell = swell
	lamps = lamps


func _place(
	random: RandomNumberGenerator, length: float, off: float, region: Region
) -> Transform3D:
	var frame := (
		line.global_transform * line.curve.sample_baked_with_rotation(random.randf() * length)
	)
	var side := -1.0 if random.randf() < 0.5 else 1.0
	var at := frame.origin + frame.basis.x.slide(Vector3.UP).normalized() * off * side
	if region:
		at.y = region.height_at(at)
	var look := (frame.origin - at).slide(Vector3.UP).normalized()
	var turn := Basis(Vector3.UP, atan2(look.x, look.z) + random.randfn(0.0, 0.25))
	return Transform3D(turn.scaled(Vector3.ONE * random.randf_range(0.88, 1.06)), at)


## A hundred candles light a road, but a hundred lights would be dear: one stands for many.
func _pools(length: float, region: Region) -> void:
	if pools_every <= 0.0:
		return
	for i in int(length / pools_every):
		var frame := line.global_transform * line.curve.sample_baked_with_rotation(i * pools_every)
		var side := frame.basis.x.slide(Vector3.UP).normalized() * (nearest + 0.6)
		for sign_of: float in [-1.0, 1.0]:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.72, 0.42)
			light.light_energy = 1.5
			light.light_specular = 0.6
			light.omni_range = 9.0
			light.omni_attenuation = 1.2
			light.distance_fade_enabled = true
			light.distance_fade_begin = 70.0
			light.distance_fade_length = 25.0
			add_child(light)
			var at := frame.origin + side * sign_of
			light.global_position = at + Vector3.UP * 1.25
			if region:
				light.global_position.y = region.height_at(at) + 1.25


func _field(mesh: String, people: Array[Transform3D]) -> void:
	if people.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = load(mesh)
	multi.instance_count = people.size()
	for i in people.size():
		multi.set_instance_transform(i, people[i])
	var node := MultiMeshInstance3D.new()
	node.top_level = true
	node.multimesh = multi
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(node)


func _shade(parameter: StringName, value: float) -> void:
	if _material:
		_material.set_shader_parameter(parameter, value)
