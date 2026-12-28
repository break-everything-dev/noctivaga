class_name Locomotion
extends Node
## Moves the body over the ground: weight, turning, slopes, steps and gravity.
##
## States decide where and how fast; this decides how that feels. Velocity is steered as a flat
## vector and gravity is kept apart, so slopes and steps never leak into the speed.

## Below this he stands.
const _STANDING := 0.05
## Metres climbed per metre walked while getting onto a step.
const _CLIMB_PACE := 1.4
const _SLOWEST_CLIMB := 1.6
## Grip on ground that is too steep.
const _STUMBLE_GRIP := 0.3
## How fast [member step_offset] is made up for.
const _SMOOTHING := 14.0
## Seconds of firm standing before a place counts as safe, so that the edge of a pit does not.
const _FIRM_AFTER := 0.8

var tuning: PlayerTuning
var body: CharacterBody3D

## Velocity over the ground, without falling.
var flat_velocity := Vector3.ZERO
var time_off_floor := 0.0
## Height at which the current fall began.
var fall_start := 0.0
## True on ground too steep to stand on properly.
var is_stumbling := false
## Where he last stood firmly, a moment ago.
var safe_ground := Transform3D.IDENTITY
## How far the model is still behind after the body dropped down a step.
var step_offset := 0.0

var _radius := 0.3
var _fall_speed := 0.0
var _ground := Vector3.UP
var _turn_speed := 0.0
## Height of the step he is getting onto, or -INF.
var _climb_goal := -INF
var _firm_for := 0.0


## [param radius] is that of the body's capsule.
func setup(new_body: CharacterBody3D, new_tuning: PlayerTuning, radius: float) -> void:
	body = new_body
	_radius = radius
	tuning = new_tuning
	body.floor_max_angle = deg_to_rad(tuning.wall_angle)
	body.floor_snap_length = tuning.step_height
	body.floor_constant_speed = true
	body.floor_stop_on_slope = true


func speed() -> float:
	return flat_velocity.length()


func is_grounded() -> bool:
	return body.is_on_floor() or time_off_floor <= tuning.coyote_time


## Walks towards [param wish], a flat direction whose length (0 to 1) scales the speed.
func drive(wish: Vector3, top_speed: float, delta: float) -> void:
	var asked := wish.length()
	var target := Vector3.ZERO
	if asked > 0.0:
		var heading := _committed_heading(wish / asked)
		var agreement := (heading.dot(-body.global_basis.z) + 1.0) * 0.5
		var kept := lerpf(tuning.reversal_speed, 1.0, smoothstep(0.0, 0.8, agreement))
		target = heading * top_speed * minf(asked, 1.0) * kept * _climb_factor(heading)
	var grip := _STUMBLE_GRIP if is_stumbling else 1.0
	flat_velocity = flat_velocity.move_toward(target, _push(target, top_speed) * grip * delta)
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
	_climb_goal = -INF
	fall_start = body.global_position.y
	safe_ground = body.global_transform


## Metres fallen since the ground was left.
func fall_height() -> float:
	return maxf(fall_start - body.global_position.y, 0.0)


func _committed_heading(wish: Vector3) -> Vector3:
	var over_jog := inverse_lerp(tuning.jog_speed, tuning.sprint_speed, speed())
	var commitment := clampf(over_jog, 0.0, 1.0) * tuning.sprint_commitment
	var heading := wish.lerp(-body.global_basis.z, commitment)
	return heading.normalized() if heading.length() > 0.2 else wish


## Acceleration for getting to [param target], in m/s2. Slowing down is even, so the distance it
## takes can be learned.
func _push(target: Vector3, top_speed: float) -> float:
	var now := speed()
	var is_fast := now > tuning.jog_speed * 1.05
	if target.length() < now - _STANDING and target.dot(flat_velocity) >= 0.0:
		if is_fast:
			return tuning.sprint_speed / tuning.sprint_stop_time
		return tuning.jog_speed / tuning.stop_time
	if now > tuning.jog_speed * 0.95:
		var gain := maxf(top_speed - tuning.jog_speed, tuning.walk_speed)
		# Turning at speed needs more push the farther the new direction is from the old.
		return gain / tuning.sprint_start_time + flat_velocity.distance_to(target) * 2.0
	return maxf(top_speed, tuning.walk_speed) / tuning.start_time


func _climb_factor(heading: Vector3) -> float:
	if not body.is_on_floor():
		return 1.0
	var steepness := _ground.angle_to(Vector3.UP) / deg_to_rad(tuning.stumble_angle)
	var uphill := -heading.dot(Vector3(_ground.x, 0.0, _ground.z).normalized())
	return 1.0 - tuning.climb_slowdown * clampf(uphill, 0.0, 1.0) * minf(steepness, 1.0)


func _travel(delta: float) -> void:
	_feel_ground()
	_slide_on_steep_ground(delta)
	var is_climbing := _climb(delta)
	if body.is_on_floor() or is_climbing:
		_fall_speed = 0.0
	else:
		_fall_speed += tuning.gravity * delta
	body.floor_snap_length = 0.0 if is_climbing else tuning.step_height
	body.velocity = flat_velocity + Vector3.DOWN * _fall_speed
	var before := body.global_position
	var was_on_floor := body.is_on_floor()
	body.move_and_slide()
	if body.is_on_floor() or is_climbing:
		time_off_floor = 0.0
		fall_start = body.global_position.y
	else:
		if time_off_floor == 0.0:
			fall_start = before.y
		time_off_floor += delta
	_remember_safe_ground(delta)
	step_offset = lerpf(step_offset, 0.0, 1.0 - exp(-_SMOOTHING * delta))
	if was_on_floor and body.is_on_floor():
		_soften_drop(before.y - body.global_position.y, delta)
	if not is_climbing:
		_lose_speed_to_walls()


func _remember_safe_ground(delta: float) -> void:
	_firm_for = _firm_for + delta if body.is_on_floor() and not is_stumbling else 0.0
	if _firm_for >= _FIRM_AFTER:
		_firm_for = 0.0
		safe_ground = body.global_transform


## Walking down stairs the body drops a whole step at once. The model follows a moment later.
func _soften_drop(drop: float, delta: float) -> void:
	var steepest := speed() * delta * tan(deg_to_rad(tuning.wall_angle))
	if drop > steepest + 0.01:
		step_offset += drop


## Running into a wall must not store speed that is let go at the corner.
func _lose_speed_to_walls() -> void:
	if body.is_on_wall():
		var real := body.get_real_velocity()
		var moved := Vector3(real.x, 0.0, real.z)
		if moved.length() < flat_velocity.length():
			flat_velocity = moved


func _slide_on_steep_ground(delta: float) -> void:
	is_stumbling = (
		body.is_on_floor() and _ground.angle_to(Vector3.UP) > deg_to_rad(tuning.stumble_angle)
	)
	if is_stumbling:
		var downhill := Vector3(_ground.x, 0.0, _ground.z).normalized()
		flat_velocity += downhill * tuning.slide_acceleration * delta


## Feels the ground under the middle of the body. The floor normal of the capsule will not do: on
## the edge of a step it leans as if the edge were a steep slope.
func _feel_ground() -> void:
	var from := body.global_position + Vector3.UP * tuning.step_height
	var query := PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * tuning.step_height * 2.5, body.collision_mask, [body.get_rid()]
	)
	var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
	_ground = hit["normal"] if not hit.is_empty() else Vector3.UP


## Lifts the body onto a low edge over a few ticks instead of bumping into it. Returns true while
## that goes on.
func _climb(delta: float) -> bool:
	if speed() < 0.3:
		_climb_goal = -INF
		return false
	var heading := flat_velocity.normalized()
	if body.is_on_floor() or _climb_goal > -INF:
		_climb_goal = _find_step(heading)
	var missing := _climb_goal - body.global_position.y
	if missing <= 0.002:
		_climb_goal = -INF
		return false
	var lift := minf(missing, maxf(speed() * _CLIMB_PACE, _SLOWEST_CLIMB) * delta)
	body.move_and_collide(Vector3.UP * lift)
	return true


## Height of an edge right in front of the feet that he can step onto, or -INF.
func _find_step(heading: Vector3) -> float:
	var here := body.global_transform
	var bump := KinematicCollision3D.new()
	if not body.test_move(
		here, heading * maxf(speed() * get_physics_process_delta_time(), 0.05), bump
	):
		return -INF
	if bump.get_normal().angle_to(Vector3.UP) <= body.floor_max_angle:
		return -INF
	var top := here.origin + heading * (_radius + 0.08) + Vector3.UP * tuning.step_height
	var query := PhysicsRayQueryParameters3D.create(
		top, top + Vector3.DOWN * tuning.step_height, body.collision_mask, [body.get_rid()]
	)
	var edge := body.get_world_3d().direct_space_state.intersect_ray(query)
	if edge.is_empty() or (edge["normal"] as Vector3).angle_to(Vector3.UP) > body.floor_max_angle:
		return -INF
	var height := (edge["position"] as Vector3).y
	# There has to be room for him up there.
	var raised := here.translated(Vector3.UP * (height - here.origin.y + 0.02))
	return -INF if body.test_move(raised, heading * 0.1) else height
