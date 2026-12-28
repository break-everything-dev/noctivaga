class_name HoundHuntState
extends HoundState
## Circles the prey in its place in the ring, runs to keep up, and waits for its turn.

## Metres from its place at which it runs, trots or sidles.
const _RUN_BEYOND := 5.0
const _TROT_BEYOND := 1.6
const _BETWEEN_GROWLS := Vector2(3.0, 8.0)

var _until_growl := 1.0


func enter(_message: Dictionary = {}) -> void:
	hound.animator.stop_action()
	_until_growl = randf_range(0.5, _BETWEEN_GROWLS.x)


func exit() -> void:
	hound.animator.look_at(null)


func think(_passed: float) -> void:
	if hound.senses.state != Senses.Awareness.HUNTING:
		go_by_awareness()
		return
	hound.animator.look_at(hound.pack.prey if hound.pack != null else null)


func physics_tick(delta: float) -> void:
	var pack := hound.pack
	if pack == null or not is_instance_valid(pack.prey):
		# It knows where, but not yet who.
		hound.mover.travel_to(hound.senses.last_known, tuning.run_speed, delta)
		return
	_growl(delta)
	var place := pack.place_for(hound)
	var left := hound.distance_to(place)
	if left > _RUN_BEYOND:
		hound.mover.travel_to(place, tuning.run_speed, delta, false)
	elif left > _TROT_BEYOND:
		hound.mover.travel_to(place, lerpf(tuning.trot_speed, tuning.run_speed, 0.25), delta, false)
	else:
		_sidle(place, pack.prey_at(), delta)


## Steps sideways along the ring without ever turning its flank to the prey.
func _sidle(place: Vector3, prey: Vector3, delta: float) -> void:
	var drift := hound.offset_to(place) * 1.8
	hound.mover.sidle(drift.limit_length(tuning.sidle_speed), hound.offset_to(prey), delta)
	var sideways := hound.mover.flat_velocity.dot(hound.mover.forward().cross(Vector3.UP))
	if absf(sideways) > 0.4 and hound.mover.speed() > 0.5:
		hound.animator.show_gait(&"circle_right" if sideways > 0.0 else &"circle_left")


func _growl(delta: float) -> void:
	_until_growl -= delta
	if _until_growl <= 0.0:
		_until_growl = randf_range(_BETWEEN_GROWLS.x, _BETWEEN_GROWLS.y)
		hound.voice(&"hound_menace")
