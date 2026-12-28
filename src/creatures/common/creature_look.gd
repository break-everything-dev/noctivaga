class_name CreatureLook
extends LookAtModifier3D
## Turns a creature's head towards what holds its interest, within what its neck can do.

const _EASE := 2.2

var _is_wanted := false


func _ready() -> void:
	duration = 0.4
	use_angle_limitation = true
	symmetry_limitation = true
	primary_limit_angle = deg_to_rad(120.0)
	secondary_limit_angle = deg_to_rad(70.0)
	influence = 0.0


func follow(target: Node3D) -> void:
	_is_wanted = target != null
	if target != null:
		target_node = get_path_to(target)


func _process(delta: float) -> void:
	influence = move_toward(influence, 0.85 if _is_wanted else 0.0, _EASE * delta)
