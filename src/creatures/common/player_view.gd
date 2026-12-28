class_name PlayerView
extends RefCounted
## What the player can see, as creatures need to know it: to strike from where they are seen, and
## to creep where they are not.

const _EYE_HEIGHT := 1.2


## True if [param who] is within [param half_angle] degrees of the middle of the picture.
static func contains(who: Node3D, half_angle: float = 40.0) -> bool:
	var camera := who.get_viewport().get_camera_3d()
	if camera == null:
		return false
	var offset := who.global_position + Vector3.UP * _EYE_HEIGHT - camera.global_position
	return rad_to_deg((-camera.global_basis.z).angle_to(offset)) < half_angle


## The same, and nothing solid is in between.
static func sees(who: Node3D, half_angle: float = 40.0) -> bool:
	if not contains(who, half_angle):
		return false
	var camera := who.get_viewport().get_camera_3d()
	var point := who.global_position + Vector3.UP * _EYE_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point, Layers.WORLD)
	return who.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
