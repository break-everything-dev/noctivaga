class_name FireHole
extends Node3D
## A vent of red fire: rest, warmth, and one round room of safety in the dark.
##
## The pictures only. Resting and saving are the chapter's business; it can place its
## checkpoint at [method seat] and call [method flare] when the Wanderer sits down.

## Metres of ground the fire lights well enough to see by.
@export var radius := 13.0:
	set(value):
		radius = value
		if is_node_ready():
			_fit()
@export_range(0.0, 1.5) var strength := 1.0
## Cold vents give no light, no sparks, and no safety.
@export var lit := true:
	set(value):
		lit = value
		if is_node_ready():
			_kindle(1.2)

var _level := 1.0
var _boost := 0.0
var _phase := randf() * 100.0

@onready var _light: OmniLight3D = $Light
@onready var _crust: MeshInstance3D = $Crust
@onready var _flames: Node3D = $Flames
@onready var _sparks: GPUParticles3D = $Sparks
@onready var _smoke: GPUParticles3D = $Smoke
@onready var _shimmer: MeshInstance3D = $Shimmer
@onready var _source: LightSource3D = $Source


func _ready() -> void:
	_level = 1.0 if lit else 0.0
	_fit()
	for index in _flames.get_child_count():
		var card := _flames.get_child(index) as MeshInstance3D
		card.set_instance_shader_parameter(&"seed", _phase + index * 3.7)
	WorldQuality.register(self)
	_kindle(0.0)


## Where he sits: the marker faces the fire.
func seat() -> Marker3D:
	return $Seat


## The fire leaps up and settles: on sitting down, on being fed, on a warning.
func flare(amount := 1.0) -> void:
	_boost = maxf(_boost, amount)
	_sparks.restart()


func apply_quality(preset: QualityPreset) -> void:
	_shimmer.visible = preset.heat_shimmer
	_light.shadow_enabled = preset.shadowed_lights > 0
	_light.distance_fade_shadow = 9.0 * preset.shadowed_lights
	_sparks.amount_ratio = preset.particles
	_smoke.amount_ratio = preset.particles


func _process(delta: float) -> void:
	_boost = move_toward(_boost, 0.0, delta * 0.45)
	var t := Time.get_ticks_msec() * 0.001 + _phase
	# Slow swell, quick lick, and now and then a gutter.
	var breath := 0.86 + 0.09 * sin(t * 1.9) + 0.07 * sin(t * 5.3 + sin(t * 0.7) * 3.0)
	breath -= 0.16 * maxf(sin(t * 0.43) * sin(t * 7.1) - 0.72, 0.0) * 3.0
	var heat := (breath + _boost * 0.8) * _level
	_light.light_energy = 30.0 * strength * heat
	_light.position = Vector3(0.10 * sin(t * 3.1), 0.95 + 0.10 * sin(t * 4.3), 0.10 * cos(t * 2.7))
	_crust.set_instance_shader_parameter(&"heat_level", clampf(heat, 0.0, 1.6))
	for index in _flames.get_child_count():
		var card := _flames.get_child(index) as MeshInstance3D
		var lift := (
			(0.72 + 0.34 * sin(t * (1.3 + index * 0.37) + index * 2.1) + _boost * 0.7) * _level
		)
		card.set_instance_shader_parameter(&"height", lift)


func _fit() -> void:
	_light.omni_range = radius * 2.2
	_source.radius = radius
	_source.strength = strength


func _kindle(seconds: float) -> void:
	_sparks.emitting = lit
	_smoke.emitting = lit
	_source.visible = lit
	var target := 1.0 if lit else 0.0
	if seconds <= 0.0:
		_level = target
		return
	create_tween().tween_property(self, "_level", target, seconds)
