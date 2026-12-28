class_name Watcher
extends Node3D
## One of the living hills that ring the Redoubt. Faces -Z when placed without a yaw.
##
## [member stir] is all a chapter needs: 0 it might be stone, 0.5 the ear trembles,
## 1 it has heard. It follows its target slowly, because nothing here is quick.

signal roused

@export_range(0.0, 1.0) var stir := 0.0
## How fast the hide answers: share of the way per second.
@export var haste := 1.6
## Turns the ear towards a sound, for the Watcher that has one.
@export var ear_target := Vector3.INF

var _shown := 0.0
var _materials: Array[ShaderMaterial] = []
var _was_roused := false

@onready var _ear: Node3D = get_node_or_null(^"Model/Ear")
@onready var _crown: Node3D = get_node_or_null(^"Crown")
@onready var _crown_light: SpotLight3D = get_node_or_null(^"Crown/Light")
@onready var _ear_rest := _ear.basis if _ear else Basis.IDENTITY


func _ready() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var material := mesh.material_override as ShaderMaterial
		if material:
			mesh.material_override = material.duplicate()
			_materials.append(mesh.material_override)
	_show(stir)


func _process(delta: float) -> void:
	if not is_equal_approx(_shown, stir):
		_show(lerpf(_shown, stir, 1.0 - exp(-delta * haste)))
	if _ear:
		_turn_ear(delta)
	if _crown:
		_crown.position.y += sin(Time.get_ticks_msec() * 0.00035) * delta * 0.9
		_crown.rotate_y(delta * 0.02)


## How far the hide has got on its way to [member stir].
func shown_stir() -> float:
	return _shown


func _show(value: float) -> void:
	_shown = value
	for material in _materials:
		material.set_shader_parameter(&"stir", value)
	if _crown_light:
		_crown_light.light_energy = (
			lerpf(1.0, 2.1, value) * (_crown_light.get_meta(&"rest") as float)
		)
	if value > 0.97 and not _was_roused:
		_was_roused = true
		roused.emit()
	elif value < 0.7:
		_was_roused = false


func _turn_ear(delta: float) -> void:
	var wanted := _ear_rest
	if ear_target.is_finite():
		var local := (_ear.get_parent() as Node3D).to_local(ear_target)
		var bearing := clampf(atan2(local.x, local.z), -0.5, 0.5)
		wanted = Basis(Vector3.UP, bearing * 0.7) * _ear_rest
	_ear.basis = _ear.basis.orthonormalized().slerp(wanted, 1.0 - exp(-delta * 0.5))
