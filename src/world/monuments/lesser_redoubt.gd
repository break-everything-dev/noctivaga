class_name LesserRedoubt
extends Node3D
## The Dark Pyramid: a mile of grey metal with nobody at the windows.
##
## [member lit] 0 to 1 lights every embrasure; [method last_light] is the one time it happens.

## 0 dark, 1 every window burns.
@export_range(0.0, 1.0) var lit := 0.0:
	set(value):
		lit = value
		if is_node_ready():
			_show()
## How badly the current gutters.
@export_range(0.0, 1.0) var unsteady := 0.0:
	set(value):
		unsteady = value
		if is_node_ready():
			_show()

@onready var _body: MeshInstance3D = $Body
@onready var _glow: OmniLight3D = $Glow


func _ready() -> void:
	_body.material_override = _body.material_override.duplicate()
	_show()


## The Earth-Current comes back once, for [param seconds], stumbling, and dies.
func last_light(seconds := 10.0) -> void:
	unsteady = 1.0
	var tween := create_tween()
	tween.tween_property(self, "lit", 0.35, 0.18)
	tween.tween_property(self, "lit", 0.05, 0.22)
	tween.tween_property(self, "lit", 1.0, 0.9).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(self, "unsteady", 0.12, 1.4)
	tween.tween_interval(maxf(seconds - 4.2, 0.5))
	tween.tween_property(self, "unsteady", 1.0, 1.1)
	tween.tween_property(self, "lit", 0.0, 1.4)
	await tween.finished


func _show() -> void:
	var material := _body.material_override as ShaderMaterial
	material.set_shader_parameter(&"lit", lit)
	material.set_shader_parameter(&"unsteady", unsteady)
	_glow.light_energy = lit * 60.0
	_glow.visible = lit > 0.01
