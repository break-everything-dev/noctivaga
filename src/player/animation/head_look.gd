class_name HeadLook
extends LookAtModifier3D
## Turns the head towards something of interest, within what a neck can do.

const _EASE_SPEED := 2.5

var _is_wanted := false


func _ready() -> void:
	duration = 0.35
	use_angle_limitation = true
	symmetry_limitation = true
	primary_limit_angle = deg_to_rad(130.0)
	secondary_limit_angle = deg_to_rad(80.0)
	influence = 0.0
	_let_hair_hang.call_deferred()


func follow(target: Node3D) -> void:
	_is_wanted = target != null
	if target != null:
		target_node = get_path_to(target)


func _process(delta: float) -> void:
	influence = move_toward(influence, 1.0 if _is_wanted else 0.0, _EASE_SPEED * delta)


func _let_hair_hang() -> void:
	HangingHair.attach(self)
