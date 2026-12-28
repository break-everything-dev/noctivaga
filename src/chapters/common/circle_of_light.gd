class_name CircleOfLight
extends Node3D
## The Circle about the Great Redoubt, which nothing evil can cross. It was two inches thick.
##
## Built at the start along the ground of the region, as an arc through this node. It curves
## round the Pyramid, which lies towards +Z. The last chapter dims it with [member power].

## Someone stepped over it.
signal crossed(outward: bool)

const _TUBE_RADIUS := 0.028
const _TUBE_SIDES := 6
const _STEP := 2.0
const _LAMP_GAP := 11.0
const _LAMP_REACH := 9.0
const _SHADER := preload("res://src/chapters/common/circle_of_light.gdshader")

## Metres from here to the middle of the Pyramid.
@export var radius := 1600.0
## Metres of it that are drawn to either side.
@export var half_length := 252.0
## Height of the trembling air over it.
@export var tremble := 2.4
@export var colour := Color(0.62, 0.86, 1.0)
## 1 as it has always been; 0 when it is starved to feed the weapons.
@export_range(0.0, 2.0) var power := 1.0:
	set(value):
		power = value
		if is_node_ready():
			_show_power()

var _materials: Array[ShaderMaterial] = []
var _lamps: Array[OmniLight3D] = []
var _sources: Array[LightSource3D] = []
var _touched_for := 100.0
var _was_outside := false
var _knows_side := false


func _ready() -> void:
	var line := _trace()
	_add_strip(line, true)
	_add_strip(line, false)
	for index in range(0, line.size(), roundi(_LAMP_GAP / _STEP)):
		_add_lamp(line[index])
	_show_power()


func _physics_process(delta: float) -> void:
	_touched_for += delta
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if player == null:
		return
	var is_outside := is_outside(player.global_position)
	if _knows_side and is_outside != _was_outside:
		_ripple(player.global_position)
		crossed.emit(is_outside)
	_was_outside = is_outside
	_knows_side = true


func _process(_delta: float) -> void:
	for material in _materials:
		material.set_shader_parameter(&"touched_for", _touched_for)


## True beyond the Circle, where nothing protects anybody.
func is_outside(point: Vector3) -> bool:
	return _middle().distance_to(point * Vector3(1.0, 0.0, 1.0)) > radius


func _ripple(point: Vector3) -> void:
	_touched_for = 0.0
	var offset := point - _middle()
	for material in _materials:
		material.set_shader_parameter(&"touched_at", atan2(offset.x, -offset.z) * radius)
	Audio.sfx(&"circle_crossed", point)


func _middle() -> Vector3:
	return (global_position + Vector3.BACK * radius) * Vector3(1.0, 0.0, 1.0)


## Points along the arc, just off the ground.
func _trace() -> PackedVector3Array:
	var line := PackedVector3Array()
	var region := Region.at(get_tree(), global_position)
	var steps := roundi(half_length / _STEP)
	for index in range(-steps, steps + 1):
		var angle := index * _STEP / radius
		var point := _middle() + Vector3(sin(angle), 0.0, -cos(angle)) * radius
		point.y = global_position.y
		if region != null and region.contains(point):
			point.y = region.height_at(point) + _TUBE_RADIUS * 2.0
		line.append(to_local(point))
	return line


func _add_strip(line: PackedVector3Array, is_tube: bool) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := _TUBE_SIDES + 1 if is_tube else 2
	for index in line.size():
		var along := (index - (line.size() - 1) * 0.5) * _STEP
		for corner in around:
			var up := float(corner) / (around - 1)
			var out := Vector3(0.0, up * tremble, 0.0)
			if is_tube:
				out = Vector3(0.0, cos(up * TAU), sin(up * TAU)) * _TUBE_RADIUS
				tool.set_normal(out.normalized())
			tool.set_uv(Vector2(along, up))
			tool.add_vertex(line[index] + out)
	for index in line.size() - 1:
		for corner in around - 1:
			var a := index * around + corner
			for vertex: int in [a, a + 1, a + around, a + 1, a + around + 1, a + around]:
				tool.add_index(vertex)
	var material := ShaderMaterial.new()
	material.shader = _SHADER
	material.set_shader_parameter(&"colour", colour)
	material.set_shader_parameter(&"is_tube", 1.0 if is_tube else 0.0)
	_materials.append(material)
	var strip := MeshInstance3D.new()
	strip.mesh = tool.commit()
	strip.material_override = material
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strip)


func _add_lamp(at: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at + Vector3.UP * 0.35
	lamp.omni_range = _LAMP_REACH
	lamp.light_color = colour
	lamp.light_volumetric_fog_energy = 0.6
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 90.0
	lamp.distance_fade_length = 40.0
	add_child(lamp)
	_lamps.append(lamp)
	var source := LightSource3D.new()
	source.position = lamp.position
	source.radius = _LAMP_REACH
	source.strength = 0.6
	add_child(source)
	_sources.append(source)


func _show_power() -> void:
	for material in _materials:
		material.set_shader_parameter(&"power", power)
	for lamp in _lamps:
		lamp.light_energy = 1.1 * power
	for source in _sources:
		source.visible = power > 0.15
