class_name GasFountain
extends Node3D
## The Great Gas Fountain: a flame eighty metres high that leaps, stands, and dies.
##
## Whoever keeps its time sets [member level], 0 to 1; the flame, the light on the walls of the
## gorge and the glow in the vent all follow. Near 0 only a blue bead is left in the vent.

@export_range(0.0, 1.0) var level := 0.0:
	set(value):
		level = value
		if is_node_ready():
			_show()
## Turn off if the scene already lights the gorge itself.
@export var own_light := true
## Energy of the light on the rocks when the flame stands at full height.
@export var light_energy := 420.0

@onready var _tongues: Node3D = $Tongues
@onready var _light: OmniLight3D = $Light
@onready var _low: OmniLight3D = $Low
@onready var _crust: MeshInstance3D = $Crust
@onready var _sparks: GPUParticles3D = $Sparks


func _ready() -> void:
	for index in _tongues.get_child_count():
		var tongue := _tongues.get_child(index) as MeshInstance3D
		tongue.set_instance_shader_parameter(&"seed", index * 4.3 + 1.0)
	WorldQuality.register(self)
	_show()


func apply_quality(preset: QualityPreset) -> void:
	_light.shadow_enabled = preset.shadowed_lights > 0
	_sparks.amount_ratio = preset.particles


func _process(_delta: float) -> void:
	if level > 0.01:
		_dance()


func _show() -> void:
	_sparks.emitting = level > 0.3
	_crust.set_instance_shader_parameter(&"heat_level", 0.30 + level * 0.9)
	_light.visible = own_light and level > 0.01
	_dance()


func _dance() -> void:
	var t := Time.get_ticks_msec() * 0.001
	for index in _tongues.get_child_count():
		var tongue := _tongues.get_child(index) as MeshInstance3D
		var sway := 0.90 + 0.12 * sin(t * (1.7 + index * 0.4) + index * 2.0)
		tongue.set_instance_shader_parameter(&"height", maxf(level * sway, 0.02))
	var shudder := 0.88 + 0.08 * sin(t * 11.0) + 0.06 * sin(t * 5.3 + 1.0)
	_light.light_energy = light_energy * level * shudder
	# The light rides up with the flame, so shadows shorten as it leaps.
	_light.position.y = 6.0 + 34.0 * level
	_low.light_energy = 1.5 + 16.0 * level * shudder
