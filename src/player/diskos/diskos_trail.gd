class_name DiskosTrail
extends MeshInstance3D
## The light that a blow leaves behind the disc: two crossed ribbons, so that it has body from
## wherever it is seen.

const _LIFETIME := 0.16
const _HALF_WIDTH := 0.2
## Two ribbons add up where they cross.
const _STRENGTH := 0.5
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
	# The disc lies between the axis of the staff and the one across it.
	for axis: Vector3 in [Vector3.UP, Vector3.BACK]:
		_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for index in _points.size():
			_add_rung(_points[index], axis, 1.0 - _ages[index] / _LIFETIME)
		_ribbon.surface_end()


func _add_rung(where: Transform3D, axis: Vector3, life: float) -> void:
	var across := (where.basis * axis).normalized() * _HALF_WIDTH * lerpf(0.3, 1.0, life)
	for side: float in [-1.0, 1.0]:
		_ribbon.surface_set_color(Color(_COLOR, life * life * _STRENGTH))
		_ribbon.surface_add_vertex(where.origin + across * side)
