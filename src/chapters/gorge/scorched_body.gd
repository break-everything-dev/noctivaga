class_name ScorchedBody
extends Extra
## Something that stood too near when the flame leapt. It lies as it fell, across the edge of the
## heat, and the half of it that lies inside is burnt white.

const _BURN := preload("res://src/chapters/gorge/scorched_body.gdshader")

## Seconds in which the fall is over, long before anybody comes here.
const _LIES_STILL_AFTER := 2.5

## What burnt it.
@export var flame: Node3D


func _ready() -> void:
	super()
	var burn := ShaderMaterial.new()
	burn.shader = _BURN
	var towards := (flame.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	burn.set_shader_parameter(&"towards", towards.normalized())
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = burn
	await get_tree().create_timer(_LIES_STILL_AFTER).timeout
	burn.set_shader_parameter(&"middle", _middle())


func _middle() -> Vector3:
	var bones := skeleton()
	var sum := Vector3.ZERO
	for bone in bones.get_bone_count():
		sum += bones.global_transform * bones.get_bone_global_pose(bone).origin
	return sum / bones.get_bone_count()
