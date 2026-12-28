class_name ThrowArc
extends MultiMeshInstance3D
## A row of motes along the way a stone would fly, fading before it lands.

const _MOTES := 16


func _ready() -> void:
	top_level = true
	visible = false
	multimesh.instance_count = _MOTES


func draw_from(from: Vector3, velocity: Vector3, seconds: float) -> void:
	global_transform = Transform3D.IDENTITY
	var gravity := ProjectSettings.get_setting("physics/3d/default_gravity") as float
	var space := get_world_3d().direct_space_state
	var previous := from
	var is_blocked := false
	for index in _MOTES:
		var share := (index + 1.0) / _MOTES
		var time := seconds * share
		var place := from + velocity * time + Vector3.DOWN * 0.5 * gravity * time * time
		if not is_blocked:
			var query := PhysicsRayQueryParameters3D.create(previous, place, Layers.WORLD)
			is_blocked = not space.intersect_ray(query).is_empty()
		var size := 0.0 if is_blocked else lerpf(1.0, 0.25, share)
		multimesh.set_instance_transform(
			index, Transform3D(Basis.from_scale(Vector3.ONE * size), place)
		)
		previous = place
