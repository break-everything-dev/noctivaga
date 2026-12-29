class_name ScorchedBody
extends Extra
## Something that stood too near when the flame leapt. It lies as it fell, and the side that the
## flame could see is burnt white.

const _BURN := preload("res://src/chapters/gorge/scorched_body.gdshader")

## What burnt it.
@export var flame: Node3D


func _ready() -> void:
	super()
	var burn := ShaderMaterial.new()
	burn.shader = _BURN
	var towards := (flame.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	burn.set_shader_parameter(&"middle", global_position)
	burn.set_shader_parameter(&"towards", towards.normalized())
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = burn
