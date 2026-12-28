class_name DiskosTrail
extends MeshInstance3D
## The ribbon of light that a blow leaves behind, drawn between hub and rim of the disc.

const _LIFETIME := 0.16
const _WIDTH_IN := 0.1
const _WIDTH_OUT := 0.2
const _COLOR := Color(0.6, 0.82, 1.0)

@export var diskos: Diskos
## The middle of the disc. The ribbon follows it.
@export var hub: Node3D

var _ribbon := ImmediateMesh.new()
var _points: Array[Transform3D] = []
var _ages := PackedFloat32Array()
var _is_drawing := false


func _ready() -> void:
	top_level = true
	mesh = _ribbon
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	diskos.swung.connect(func(_index: int) -> void: _is_drawing = true)
	diskos.swing_ended.connect(func() -> void: _is_drawing = false)


func _process(delta: float) -> void:
	global_transform = Transform3D.IDENTITY
	for index in _ages.size():
		_ages[index] += delta
	while not _ages.is_empty() and _ages[0] > _LIFETIME:
		_ages.remove_at(0)
		_points.remove_at(0)
	if _is_drawing:
		_points.append(hub.get_global_transform_interpolated())
		_ages.append(0.0)
	_draw_ribbon()


func _draw_ribbon() -> void:
	_ribbon.clear_surfaces()
	if _points.size() < 2:
		return
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in _points.size():
		var life := 1.0 - _ages[index] / _LIFETIME
		var color := Color(_COLOR, life * life)
		var up := _points[index].basis.y.normalized()
		for reach: float in [-_WIDTH_IN, _WIDTH_OUT]:
			_ribbon.surface_set_color(color)
			_ribbon.surface_add_vertex(_points[index].origin + up * reach * lerpf(0.4, 1.0, life))
	_ribbon.surface_end()
