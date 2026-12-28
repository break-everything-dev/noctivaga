class_name QuietCity
extends Node3D
## The lights of a strange city that has never shown life, and never let one light go out.
## A far vista: put it two to six kilometres away.

@export var towers := 190
@export var reach := 900.0
@export var tallest := 230.0
@export var seed_number := 12


func _ready() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed_number
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = BoxMesh.new()
	multi.instance_count = towers
	for i in towers:
		var off := Vector2(random.randfn(0.0, 0.42), random.randfn(0.0, 0.20)) * reach
		var tall := (
			tallest * exp(-off.length() / (reach * 0.55)) * random.randf_range(0.35, 1.1) + 22.0
		)
		var size := Vector3(random.randf_range(26, 64), tall, random.randf_range(26, 64))
		var at := Vector3(off.x, tall * 0.5 - 6.0, off.y)
		multi.set_instance_transform(i, Transform3D(Basis().scaled(size), at))
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	var material := ShaderMaterial.new()
	material.shader = load("res://src/world/places/quiet_city.gdshader")
	node.material_override = material
	node.custom_aabb = VastMesh.EVERYWHERE
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
