class_name CameraObstacles
extends Node
## Keeps walls and rocks from coming between the camera and the Wanderer.
##
## A ball is swept from the shoulder to where the camera wants to be. Feelers on both sides let
## it start giving way before it has to, which is what makes the difference between gliding past a
## pillar and jumping over it.

var _tuning: CameraTuning
var _body: CollisionObject3D
var _distance := 3.4
var _speed := 0.0
var _clear_for := 0.0
var _ball := SphereShape3D.new()


func setup(tuning: CameraTuning, body: CollisionObject3D) -> void:
	_tuning = tuning
	_body = body
	_ball.radius = tuning.radius


func reset(distance_now: float) -> void:
	_distance = distance_now
	_speed = 0.0


## The point over the shoulder, or nearer to the head if a wall is there.
func shoulder_point(pivot: Vector3, offset: Vector3) -> Vector3:
	return pivot + offset * _free_share(pivot, offset)


## Metres the camera may stay behind [param from] in this moment.
func distance(from: Vector3, yaw: float, pitch: float, wanted: float, delta: float) -> float:
	var hard := wanted * _free_share(from, _back(yaw, pitch) * wanted)
	var soft := hard
	for index in _tuning.feeler_angles.size():
		var angle := _tuning.feeler_angles[index]
		# The farther out the feeler, the less it matters.
		var weight := 0.6 / (index + 1.0)
		for side: float in [-angle, angle]:
			var free := wanted * _free_share(from, _back(yaw + side, pitch) * wanted)
			soft = minf(soft, lerpf(wanted, free, weight))
	var target := maxf(minf(hard, soft), _tuning.closest)
	_clear_for = _clear_for + delta if target > _distance else 0.0
	if target < _distance:
		_move(target, _tuning.pull_in_time, delta)
	elif _clear_for > _tuning.let_out_delay:
		_move(target, _tuning.let_out_time, delta)
	else:
		_speed = 0.0
	# Nothing may ever stand between him and the camera, smooth or not.
	_distance = clampf(_distance, _tuning.closest, maxf(hard, _tuning.closest))
	return _distance


func _move(target: float, time: float, delta: float) -> void:
	var spring := Springs.damp(_distance, target, _speed, time, delta)
	_distance = spring.x
	_speed = spring.y


func _back(yaw: float, pitch: float) -> Vector3:
	return Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0.0)).z


func _free_share(from: Vector3, motion: Vector3) -> float:
	if motion.length_squared() < 0.0001:
		return 1.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _ball
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = motion
	query.collision_mask = Layers.WORLD
	query.exclude = [_body.get_rid()]
	return _body.get_world_3d().direct_space_state.cast_motion(query)[0]
