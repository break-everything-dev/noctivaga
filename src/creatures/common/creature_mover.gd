class_name CreatureMover
extends Node
## Moves a creature with weight: it pushes off, leans into arcs, brakes, and cannot turn on the
## spot at a run.
##
## States say where and how fast, once every tick. Paths come from the navigation mesh when the
## chapter has one; without one it walks straight and feels its way around obstacles.

## Seconds between two looks for a new path, and how far the goal may move before one is needed.
const _REPLAN_TIME := 0.35
const _REPLAN_DISTANCE := 0.8
const _FEEL_INTERVAL := 0.12
const _FEELER_ANGLE := 0.6
const _FEELER_HEIGHT := 0.7
## Turning errors in radians at which it starts and finishes slowing down for a corner.
const _CORNER_FROM := 0.5
const _CORNER_TO := 1.9
const _LEAST_BRAKED := 0.18

## Asks the navigation server for paths and for room. Optional.
@export var agent: NavigationAgent3D

## Where it faces, in radians about Y.
var heading := 0.0
## Radians per second it is turning.
var turning := 0.0
## Velocity over the ground, without falling.
var flat_velocity := Vector3.ZERO
## Change of speed along the way it faces, in m/s2.
var push := 0.0
## The slope it stands on, smoothed.
var ground := Vector3.UP
var is_flying := false
## Multiplies how hard it pushes off, brakes and turns, for creatures that have two tempers.
var urgency := 1.0

var _body: CharacterBody3D
var _tuning: CreatureTuning
var _fall_speed := 0.0
var _leap_left := 0.0
var _leap_gravity := 0.0
var _until_replan := 0.0
var _goal := Vector3.INF
var _until_feel := randf() * _FEEL_INTERVAL
var _detour := 0.0
var _room := Vector3.ZERO
var _asked := Vector3.ZERO


func setup(body: CharacterBody3D, tuning: CreatureTuning) -> void:
	_body = body
	_tuning = tuning
	heading = body.rotation.y
	body.floor_max_angle = deg_to_rad(tuning.steepest)
	body.floor_snap_length = 0.5
	body.floor_constant_speed = true
	if agent != null:
		agent.velocity_computed.connect(_on_velocity_computed)


func speed() -> float:
	return flat_velocity.length()


func is_backing_away() -> bool:
	return flat_velocity.dot(forward()) < -0.5 * speed()


## The way it faces.
func forward() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


## Forgets all motion, after being put somewhere.
func halt(new_heading: float) -> void:
	heading = new_heading
	turning = 0.0
	flat_velocity = Vector3.ZERO
	push = 0.0
	is_flying = false
	_fall_speed = 0.0
	_goal = Vector3.INF
	_body.rotation = Vector3(0.0, heading, 0.0)
	_body.velocity = Vector3.ZERO


# --- On the ground ---


## One step along the way to [param point]. Slows down in time to stop there unless told not to.
## Returns the distance left.
func travel_to(point: Vector3, pace: float, delta: float, stops: bool = true) -> float:
	var left := _flat(point - _body.global_position).length()
	var corner := _next_corner(point, delta)
	var direction := _flat(corner - _body.global_position)
	if stops:
		var brake_distance := maxf(pace * pace / (2.0 * _tuning.braking), 0.6)
		pace *= clampf(left / brake_distance, _LEAST_BRAKED, 1.0)
	steer(direction, pace, delta)
	return left


## Runs the way it faces while turning towards [param direction].
func steer(direction: Vector3, pace: float, delta: float) -> void:
	if direction.length_squared() < 0.0001:
		stand(delta)
		return
	var wanted := _with_room(direction.normalized() * pace, delta)
	var error := _turn_towards(wanted, delta)
	var sharpness := smoothstep(_CORNER_FROM, _CORNER_TO, absf(error))
	var target := wanted.length() * lerpf(1.0, _tuning.corner_speed, sharpness)
	var now := maxf(flat_velocity.dot(forward()), 0.0)
	var strength := (_tuning.acceleration if target > now else _tuning.braking) * urgency
	var next := move_toward(now, target, strength * delta)
	push = (next - now) / delta
	# What is left of sideways motion dies away; paws grip.
	var slip := flat_velocity - forward() * flat_velocity.dot(forward())
	flat_velocity = forward() * next + slip.move_toward(Vector3.ZERO, _tuning.grip * delta)
	_slide(delta)


## Steps in any direction while facing another: sidling, backing away, dragging.
func sidle(velocity: Vector3, facing: Vector3, delta: float) -> void:
	_turn_towards(facing, delta)
	var wanted := _with_room(velocity, delta)
	var before := flat_velocity
	flat_velocity = flat_velocity.move_toward(wanted, _tuning.acceleration * urgency * delta)
	push = (flat_velocity - before).dot(forward()) / delta
	_slide(delta)


## Stands, turning towards [param facing] if one is given.
func stand(delta: float, facing: Vector3 = Vector3.ZERO) -> void:
	if facing.is_zero_approx():
		turning = move_toward(turning, 0.0, deg_to_rad(_tuning.turn_rate) * 6.0 * delta)
	else:
		_turn_towards(facing, delta)
	_asked = Vector3.ZERO
	var before := flat_velocity
	flat_velocity = flat_velocity.move_toward(Vector3.ZERO, _tuning.braking * urgency * delta)
	push = (flat_velocity - before).dot(forward()) / delta
	_slide(delta)


# --- In the air ---


## Springs to a point on the ground in [param seconds], at most [param arc] metres above the
## straight line. Keep calling [method fly] until it returns true.
func leap(to: Vector3, seconds: float, arc: float) -> void:
	is_flying = true
	var way := to - _body.global_position
	flat_velocity = _flat(way) / seconds
	_leap_left = seconds
	_leap_gravity = 8.0 * arc / (seconds * seconds)
	_fall_speed = -way.y / seconds - _leap_gravity * seconds * 0.5
	push = 0.0
	turning = 0.0
	_body.floor_snap_length = 0.0


## Returns true on landing.
func fly(delta: float) -> bool:
	_leap_left -= delta
	_fall_speed += (_leap_gravity if _leap_left > 0.0 else _tuning.gravity) * delta
	_body.velocity = flat_velocity + Vector3.DOWN * _fall_speed
	_body.move_and_slide()
	if _body.is_on_wall():
		flat_velocity = _flat(_body.get_real_velocity())
	if _body.is_on_floor() and _fall_speed > 0.0:
		land()
	return not is_flying


func land() -> void:
	is_flying = false
	_fall_speed = 0.0
	_body.floor_snap_length = 0.5


# --- Workings ---


## Turns as fast as weight allows and returns how far there is still to turn.
func _turn_towards(direction: Vector3, delta: float) -> float:
	if direction.length_squared() < 0.0001:
		return 0.0
	var error := angle_difference(heading, atan2(-direction.x, -direction.z))
	var limit := deg_to_rad(_tuning.turn_rate) * urgency
	limit = minf(limit, _tuning.grip * urgency / maxf(speed(), 0.1))
	# Easing off near the goal keeps the head from wagging.
	var wanted := clampf(error * 7.0, -limit, limit)
	turning = move_toward(turning, wanted, limit * 7.0 * delta)
	heading = wrapf(heading + turning * delta, -PI, PI)
	_body.rotation.y = heading
	return error


func _slide(delta: float) -> void:
	if _body.is_on_floor():
		_fall_speed = 0.0
		ground = ground.lerp(_body.get_floor_normal(), 1.0 - exp(-9.0 * delta)).normalized()
	else:
		_fall_speed += _tuning.gravity * delta
	_body.velocity = flat_velocity + Vector3.DOWN * _fall_speed
	_body.move_and_slide()
	if _body.is_on_wall():
		var real := _flat(_body.get_real_velocity())
		if real.length() < flat_velocity.length():
			flat_velocity = real


func _next_corner(point: Vector3, delta: float) -> Vector3:
	if not _has_mesh():
		return _body.global_position + _feel_the_way(_flat(point - _body.global_position), delta)
	_until_replan -= delta
	if _until_replan <= 0.0 and _goal.distance_to(point) > _REPLAN_DISTANCE:
		_until_replan = _REPLAN_TIME
		_goal = point
		agent.target_position = point
	if agent.is_navigation_finished():
		return point
	return agent.get_next_path_position()


func _has_mesh() -> bool:
	if agent == null:
		return false
	var map := agent.get_navigation_map()
	return (
		NavigationServer3D.map_get_iteration_id(map) > 0
		and not NavigationServer3D.map_get_regions(map).is_empty()
	)


## Bends the way around whatever is right ahead, when there is no mesh to plan on.
func _feel_the_way(direction: Vector3, delta: float) -> Vector3:
	_until_feel -= delta
	if _until_feel <= 0.0:
		_until_feel = _FEEL_INTERVAL
		_detour = _find_detour(direction)
	return direction.rotated(Vector3.UP, _detour)


func _find_detour(direction: Vector3) -> float:
	var reach := 1.4 + speed() * 0.5
	if direction.length() < reach or not _is_blocked(direction, reach):
		return 0.0
	# Try the side it already took first, so that it does not dither in front of a wall.
	var side := signf(_detour) if _detour != 0.0 else (1.0 if randf() < 0.5 else -1.0)
	for step: float in [1.0, 2.0, 3.0]:
		for way: float in [side, -side]:
			if not _is_blocked(direction.rotated(Vector3.UP, _FEELER_ANGLE * step * way), reach):
				return _FEELER_ANGLE * step * way
	return PI * side


func _is_blocked(direction: Vector3, reach: float) -> bool:
	var from := _body.global_position + Vector3.UP * _FEELER_HEIGHT
	var to := from + direction.normalized() * reach
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)
	var hit := _body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	return (hit["normal"] as Vector3).angle_to(Vector3.UP) > _body.floor_max_angle


## Asks the avoidance simulation and adds the correction it gave last time.
func _with_room(wanted: Vector3, _delta: float) -> Vector3:
	if agent == null or not agent.avoidance_enabled:
		return wanted
	_asked = wanted
	# Setting the velocity on the node does not reach the simulation while there is no path.
	NavigationServer3D.agent_set_velocity(agent.get_rid(), wanted)
	var bent := wanted + _room
	return bent if bent.dot(wanted) > 0.0 else wanted * 0.3 + _room


func _on_velocity_computed(safe: Vector3) -> void:
	var correction := _flat(safe - _asked) if not _asked.is_zero_approx() else Vector3.ZERO
	_room = _room.lerp(correction, 0.3)


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
