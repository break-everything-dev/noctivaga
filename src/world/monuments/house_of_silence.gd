class_name HouseOfSilence
extends Node3D
## "And in that House were many lights, and no sound." Faces -Z, 45 m from end to end, two
## storeys and a deep roof; its one door stands open for ever and can be walked into.
##
## [member regard] is how far it has noticed someone, 0 to 1. Its lights stay perfectly steady
## at every value: nothing here may flicker. The ground mist keeps away from it. Leave the hill
## round it bare for 50 m ([code]"clear": 50[/code] on the set piece in the region layout), and
## let the path come straight up to the steps.

@export_range(0.0, 1.0) var regard := 0.0:
	set(value):
		regard = value
		if is_node_ready():
			_show()
## Metres within which the mist does not come.
@export var clearing := 58.0

@onready var _walls: MeshInstance3D = $Model/Walls
@onready var _carpet: MeshInstance3D = $Carpet
@onready var _lamps: Array[Light3D] = [$DoorLight, $Porch, $West, $East]
@onready var _rest: Array[float] = [
	_lamps[0].light_energy, _lamps[1].light_energy, _lamps[2].light_energy, _lamps[3].light_energy
]


func _ready() -> void:
	_walls.material_override = _walls.material_override.duplicate()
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


func _show() -> void:
	for mesh: MeshInstance3D in [_walls, _carpet]:
		(mesh.material_override as ShaderMaterial).set_shader_parameter(&"regard", regard)
	for index in _lamps.size():
		_lamps[index].light_energy = _rest[index] * lerpf(1.0, 1.6, regard)


func _clear_the_air(radius: float) -> void:
	var at := global_position
	RenderingServer.global_shader_parameter_set(&"nv_clearing", Vector4(at.x, at.y, at.z, radius))
