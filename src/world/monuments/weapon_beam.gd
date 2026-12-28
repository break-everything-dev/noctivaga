class_name WeaponBeam
extends Node3D
## One of the ancient weapons in the flank of the Redoubt: a second of terrible day.
##
## Aims from its own place at a point kilometres off. The whole Land is lit by a directional
## light from the beam's own direction, so every rock and creature throws one hard shadow.

## Lux of the glare at its height. [code]comfort.flashes[/code] scales it.
@export var glare := 3.2
@export var colour := Color(0.80, 0.90, 1.0)
@export var width := 42.0

@onready var _beam: MeshInstance3D = $Beam
@onready var _day: DirectionalLight3D = $Day


func _ready() -> void:
	_beam.material_override = _beam.material_override.duplicate()
	_beam.visible = false
	_day.visible = false


func fire(target: Vector3) -> void:
	var from := global_position
	var way := target - from
	_beam.global_transform = Transform3D(
		Basis(Quaternion(Vector3.UP, way.normalized())).scaled_local(
			Vector3(width, way.length(), width)
		),
		from
	)
	_beam.visible = true
	_day.visible = true
	_day.look_at_from_position(from, target, Vector3.UP)
	var gentle := _flash_setting()
	var tween := create_tween()
	tween.tween_method(_shine.bind(gentle), 0.0, 1.0, 1.9)
	await tween.finished
	_beam.visible = false
	_day.visible = false


## t runs 0 to 1: a thread, the full stroke, and a long afterglow.
func _shine(t: float, gentle: float) -> void:
	var gather := smoothstep(0.0, 0.10, t) * 0.12
	var stroke := smoothstep(0.10, 0.13, t) * exp(-maxf(t - 0.13, 0.0) * 5.5)
	var level := gather + stroke
	var material := _beam.material_override as ShaderMaterial
	material.set_shader_parameter(&"power", level)
	material.set_shader_parameter(&"head", smoothstep(0.02, 0.13, t))
	_day.light_color = colour
	_day.light_energy = stroke * glare * lerpf(0.25, 1.0, gentle)


func _flash_setting() -> float:
	var settings := get_node_or_null(^"/root/Settings")
	return settings.call(&"get_value", &"comfort.flashes") if settings else 1.0
