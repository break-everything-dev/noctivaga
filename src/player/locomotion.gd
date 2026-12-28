class_name Locomotion
extends Node
## Moves the body over the ground: weight, turning, slopes, steps and gravity.
##
## States decide where and how fast; this decides how that feels. Velocity is steered as a flat
## vector and gravity is kept apart, so slopes and steps never leak into the speed.

## Below this he stands.
const _STANDING := 0.05

var tuning: PlayerTuning
var body: CharacterBody3D

## Velocity over the ground, without falling.
var flat_velocity := Vector3.ZERO
var time_off_floor := 0.0
## Height at which the current fall began.
var fall_start := 0.0
## True on ground too steep to stand on properly.
var is_stumbling := false
## How far the last step lifted the body; the model catches up smoothly.
var step_offset := 0.0

var _fall_speed := 0.0
var _turn_speed := 0.0


func setup(new_body: CharacterBody3D, new_tuning: PlayerTuning) -> void:
	body = new_body
	tuning = new_tuning
	body.floor_max_angle = deg_to_rad(tuning.wall_angle)
	body.floor_snap_length = tuning.step_height
	body.floor_constant_speed = true
	body.floor_stop_on_slope = true


func speed() -> float:
	return flat_velocity.length()


func is_grounded() -> bool:
	return body.is_on_floor() or time_off_floor <= tuning.coyote_time


## Walks towards [param wish] (flat, length 0 to 1 as asked for by the stick).
func drive(wish: Vector3, top_speed: float, delta: float) -> void:
	var asked := wish.length()
	var target := Vector3.ZERO
	if asked > 0.0:
		var heading := _committed_heading(wish / asked)
		var agreement := (heading.dot(-body.global_basis.z) + 1.0) * 0.5
		var kept := lerpf(tuning.reversal_speed, 1.0, smoothstep(0.0, 0.8, agreement))
		target = heading * top_speed * minf(asked, 1.0) * kept * _climb_factor(heading)
	flat_velocity = flat_velocity.move_toward(target, _push(target, top_speed) * delta)
	_travel(delta)


## Moves at exactly this flat velocity, for dodges and lunges.
func glide(velocity: Vector3, delta: float) -> void:
	flat_velocity = velocity
	_travel(delta)


## Keeps the momentum in the air with a little steering.
func drift(wish: Vector3, delta: float) -> void:
	var target := wish * maxf(speed(), tuning.walk_speed)
	flat_velocity = flat_velocity.move_toward(target, tuning.air_control * delta)
	_travel(delta)


## Turns smoothly towards a flat direction. [param quickness] above 1 turns faster.
func face(direction: Vector3, delta: float, quickness: float = 1.0) -> void:
	if direction.length_squared() < 0.0001:
		_turn_speed = 0.0
		return
	var pace := clampf(speed() / tuning.sprint_speed, 0.0, 1.0)
	var time := lerpf(tuning.turn_time_slow, tuning.turn_time_fast, pace) / quickness
	var wanted := atan2(-direction.x, -direction.z)
	var error := angle_difference(body.rotation.y, wanted)
	# A critically damped spring: quick to answer, never overshoots, no jerk at either end.
	var omega := 2.0 / time
	var decay := exp(-omega * delta)
	var change := (_turn_speed - omega * error) * delta
	_turn_speed = (_turn_speed - omega * change) * decay
	body.rotation.y += error - (error - change) * decay
	body.rotation.y = wrapf(body.rotation.y, -PI, PI)


## Forgets all motion, after being put somewhere.
func halt() -> void:
	flat_velocity = Vector3.ZERO
	body.velocity = Vector3.ZERO
	_fall_speed = 0.0
	_turn_speed = 0.0
	time_off_floor = 0.0
	step_offset = 0.0
	fall_start = body.global_position.y


## Metres fallen since the ground was left.
func fall_height() -> float:
	return maxf(fall_start - body.global_position.y, 0.0)


func _committed_heading(wish: Vector3) -> Vector3:
	var over_jog := inverse_lerp(tuning.jog_speed, tuning.sprint_speed, speed())
	var commitment := clampf(over_jog, 0.0, 1.0) * tuning.sprint_commitment
	var heading := wish.lerp(-body.global_basis.z, commitment)
	return heading.normalized() if heading.length() > 0.2 else wish


## Acceleration for getting to [param target], in m/s2.
func _push(target: Vector3, top_speed: float) -> float:
	var now := speed()
	if target.length() < now - _STANDING and target.dot(flat_velocity) >= 0.0:
		var fast := now > tuning.jog_speed * 1.05
		return (
			maxf(now, tuning.walk_speed) / (tuning.sprint_stop_time if fast else tuning.stop_time)
		)
	if now > tuning.jog_speed * 0.95:
		return (
			maxf(top_speed - tuning.jog_speed, tuning.walk_speed) / tuning.sprint_start_time
			+ flat_velocity.distance_to(target) * 2.0
		)
	return maxf(top_speed, tuning.walk_speed) / tuning.start_time


func _climb_factor(heading: Vector3) -> float:
	if not body.is_on_floor():
		return 1.0
	var normal := body.get_floor_normal()
	var steepness := body.get_floor_angle() / deg_to_rad(tuning.stumble_angle)
	var uphill := -heading.dot(Vector3(normal.x, 0.0, normal.z).normalized())
	return 1.0 - tuning.climb_slowdown * clampf(uphill, 0.0, 1.0) * minf(steepness, 1.0)


func _travel(delta: float) -> void:
	_slide_on_steep_ground(delta)
	if body.is_on_floor():
		_fall_speed = 0.0
		_step_up(delta)
	else:
		_fall_speed += tuning.gravity * delta
	step_offset = lerpf(step_offset, 0.0, 1.0 - exp(-18.0 * delta))
	body.velocity = flat_velocity + Vector3.DOWN * _fall_speed
	var before := body.global_position
	body.move_and_slide()
	if body.is_on_floor():
		time_off_floor = 0.0
		fall_start = body.global_position.y
	else:
		if time_off_floor == 0.0:
			fall_start = before.y
		time_off_floor += delta
	_lose_speed_to_walls()


## Running into a wall must not store speed that is let go at the corner.
func _lose_speed_to_walls() -> void:
	if body.is_on_wall():
		var real := body.get_real_velocity()
		var moved := Vector3(real.x, 0.0, real.z)
		if moved.length() < flat_velocity.length():
			flat_velocity = moved


func _slide_on_steep_ground(delta: float) -> void:
	is_stumbling = (
		body.is_on_floor() and body.get_floor_angle() > deg_to_rad(tuning.stumble_angle)
	)
	if is_stumbling:
		var normal := body.get_floor_normal()
		var downhill := Vector3(normal.x, 0.0, normal.z).normalized()
		flat_velocity += downhill * tuning.slide_acceleration * delta


## Lifts the body onto a low edge that it would otherwise bump into.
func _step_up(delta: float) -> void:
	var motion := flat_velocity * delta
	if motion.length() < 0.005:
		return
	var here := body.global_transform
	var ahead := motion.normalized() * maxf(motion.length(), 0.08)
	var bump := KinematicCollision3D.new()
	if not body.test_move(here, ahead, bump):
		return
	if bump.get_normal().angle_to(Vector3.UP) <= body.floor_max_angle:
		return
	var raised := here.translated(Vector3.UP * tuning.step_height)
	if body.test_move(here, Vector3.UP * tuning.step_height) or body.test_move(raised, ahead):
		return
	var landing := KinematicCollision3D.new()
	var over := raised.translated(ahead)
	if not body.test_move(over, Vector3.DOWN * tuning.step_height, landing):
		return
	if landing.get_normal().angle_to(Vector3.UP) > body.floor_max_angle:
		return
	var rise := tuning.step_height + landing.get_travel().y
	if rise > 0.01:
		body.global_position.y += rise
		step_offset -= rise
