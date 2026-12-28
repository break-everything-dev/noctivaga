class_name HouseOfSilence
extends Node3D
## "And in that House were many lights, and no sound." Faces -Z; its doors never close.
##
## [member regard] is how far it has noticed someone, 0 to 1. Its lights stay perfectly
## steady at every value: nothing here may flicker.

@export_range(0.0, 1.0) var regard := 0.0:
	set(value):
		regard = value
		if is_node_ready():
			_show()

@onready var _walls: MeshInstance3D = $Model/Walls
@onready var _path: SpotLight3D = $DoorLight
@onready var _loom: OmniLight3D = $Glow
@onready var _path_energy := _path.light_energy
@onready var _loom_energy := _loom.light_energy


func _ready() -> void:
	_walls.material_override = _walls.material_override.duplicate()
	WorldQuality.register(self)
	_show()


## The middle of the threshold, facing in.
func threshold() -> Marker3D:
	return $Threshold


func apply_quality(preset: QualityPreset) -> void:
	_path.shadow_enabled = preset.shadowed_lights > 0


func _show() -> void:
	(_walls.material_override as ShaderMaterial).set_shader_parameter(&"regard", regard)
	_path.light_energy = _path_energy * lerpf(1.0, 1.9, regard)
	_loom.light_energy = _loom_energy * lerpf(1.0, 1.6, regard)
