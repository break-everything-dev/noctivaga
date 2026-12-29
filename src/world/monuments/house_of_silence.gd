class_name HouseOfSilence
extends Node3D
## "And in that House were many lights, and no sound." Faces -Z. One thing about it is homely:
## the door, which stands open for ever and can be walked into. The wall behind that door does
## not stop. It is 109 m wide, 60 m deep and 160 m high, and nobody has seen the roof.
##
## [member regard] is how far it has noticed someone, 0 to 1. Its lights stay perfectly steady
## at every value: nothing here may flicker, and even the air about its top never moves. Leave
## the hill round it bare ([code]"clear": 70[/code] on the set piece in the region layout), give
## it level ground for 60 m to every side, and let the path come straight up to the steps.

@export_range(0.0, 1.0) var regard := 0.0:
	set(value):
		regard = value
		if is_node_ready():
			_show()
## Metres within which the mist does not come.
@export var clearing := 95.0

var _rest: Array[float] = []

@onready var _walls: MeshInstance3D = $Model/Walls
@onready var _upper: MeshInstance3D = $Model/Upper
@onready var _carpet: MeshInstance3D = $Carpet
@onready var _windows: OmniLight3D = $Windows
@onready var _lamps: Array[Light3D] = [$DoorLight, $Porch, $West, $East, _windows]


func _ready() -> void:
	for lamp in _lamps:
		_rest.append(lamp.light_energy)
	_walls.material_override = _walls.material_override.duplicate()
	_upper.material_override = _upper.material_override.duplicate()
	_carpet.material_override = _carpet.material_override.duplicate()
	WorldQuality.register(self)
	_show()
	_clear_the_air(clearing)


func _exit_tree() -> void:
	_clear_the_air(0.0)


## The middle of the threshold, facing in.
func threshold() -> Marker3D:
	return $Threshold


func apply_quality(preset: QualityPreset) -> void:
	_lamps[0].shadow_enabled = preset.shadowed_lights > 0
	# Whoever walks up the hill throws a long shadow away from it.
	_windows.shadow_enabled = preset.shadowed_lights > 2


func _show() -> void:
	for mesh: MeshInstance3D in [_walls, _upper, _carpet]:
		(mesh.material_override as ShaderMaterial).set_shader_parameter(&"regard", regard)
	for index in _lamps.size():
		_lamps[index].light_energy = _rest[index] * lerpf(1.0, 1.6, regard)


func _clear_the_air(radius: float) -> void:
	var at := global_position
	RenderingServer.global_shader_parameter_set(&"nv_clearing", Vector4(at.x, at.y, at.z, radius))
