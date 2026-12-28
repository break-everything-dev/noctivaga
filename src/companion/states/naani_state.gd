class_name NaaniState
extends State
## Shared ground of Naani's states.

@onready var naani := owner as Naani
@onready var tuning := naani.tuning
@onready var gait := naani.gait


func go(state: StringName, message: Dictionary = {}) -> bool:
	machine.travel(state, message)
	return true


## Stands still, turning towards [param facing] if there is something to face.
func stand(delta: float, facing: Vector3 = Vector3.ZERO) -> void:
	naani.locomotion.drive(Vector3.ZERO, gait.walk_speed, delta)
	naani.locomotion.face(facing, delta, 0.5)
	naani.animator.move(naani.locomotion.flat_velocity, _gait_name())


## Moves with this velocity, facing the way she goes unless told otherwise.
func move(velocity: Vector3, delta: float, facing: Vector3 = Vector3.ZERO) -> void:
	var speed := velocity.length()
	var wish := velocity / maxf(speed, 0.001) if speed > 0.05 else Vector3.ZERO
	naani.locomotion.drive(wish, speed, delta)
	naani.locomotion.face(facing if not facing.is_zero_approx() else wish, delta)
	naani.animator.move(naani.locomotion.flat_velocity, _gait_name())


func _gait_name() -> StringName:
	return &"crouch" if naani.is_crouched else &"stand"
