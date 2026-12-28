class_name KilnGlow
extends Node3D
## The fire of one of the Giants' Kilns: red and fitful, with great belches.
## Put it in the mouth of a kiln; -Z is where the mouth looks.

## Seconds between belches, on average.
@export var belch_every := 9.0
@export var energy := 110.0

var _wait := 3.0
var _heat := 0.0
var _phase := randf() * 50.0

@onready var _light: OmniLight3D = $Light
@onready var _sparks: GPUParticles3D = $Sparks


func _ready() -> void:
	WorldQuality.register(self)


func apply_quality(preset: QualityPreset) -> void:
	_light.shadow_enabled = preset.shadowed_lights > 2
	_sparks.amount_ratio = 0.25 * preset.particles


## A gout of fire now: for a giant that feeds it.
func belch() -> void:
	_heat = 1.0
	_sparks.amount_ratio = WorldQuality.current().particles


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = belch_every * randf_range(0.5, 1.6)
		belch()
	_heat = move_toward(_heat, 0.0, delta * 0.45)
	if _heat < 0.3:
		_sparks.amount_ratio = 0.25 * WorldQuality.current().particles
	var t := Time.get_ticks_msec() * 0.001 + _phase
	var fitful := 0.55 + 0.25 * sin(t * 1.3) * sin(t * 0.47) + 0.12 * sin(t * 6.1)
	_light.light_energy = energy * (fitful + _heat * 1.3)
