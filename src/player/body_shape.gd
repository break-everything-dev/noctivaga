class_name BodyShape
extends CollisionShape3D
## The capsule that stands for the body, lower when crouched.

@export var standing_height := 1.8
@export var crouched_height := 1.15


func set_crouched(crouched: bool) -> void:
	var height := crouched_height if crouched else standing_height
	(shape as CapsuleShape3D).height = height
	position.y = height * 0.5
