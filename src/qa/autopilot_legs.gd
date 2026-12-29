class_name AutopilotLegs
extends RefCounted
## Walks the autopilot towards a point and keeps the camera facing the way it goes.

const _TURN_GAIN := 1.6
## The height at which the view rests, in radians.
const _LEVEL := -0.14
## Seconds on one spot before it tries to get around whatever is there.
const _STUCK_AFTER := 0.8
const _DETOUR_TIME := 0.7

var _hands: AutopilotHands
var _still_for := 0.0
var _detour_left := 0.0
var _detour_side := 1.0


func _init(hands: AutopilotHands) -> void:
	_hands = hands


## Leans the stick towards [param point]. [param push] is 0 to 1; below about 0.6 he walks.
func go(player: Player, point: Vector3, push: float, delta: float) -> void:
	var direction := (point - player.global_position) * Vector3(1.0, 0.0, 1.0)
	direction = direction.normalized()
	_notice_obstacles(player, delta)
	if _detour_left > 0.0:
		direction = direction.rotated(Vector3.UP, _detour_side * 1.15)
	steer(player, direction * push)
	look(player, point)


## Leans the stick in a flat world direction.
func steer(player: Player, direction: Vector3) -> void:
	var stick := direction.rotated(Vector3.UP, -player.camera.yaw())
	_hands.lean(&"move_left", &"move_right", stick.x)
	_hands.lean(&"move_forward", &"move_back", stick.z)


func look(player: Player, point: Vector3) -> void:
	var offset := point - player.global_position
	var error := angle_difference(player.camera.yaw(), atan2(-offset.x, -offset.z))
	var turn := 0.0 if absf(error) < 0.12 else clampf(error * _TURN_GAIN, -1.0, 1.0)
	_hands.lean(&"look_right", &"look_left", turn)
	# Somebody who has looked about in a scene looks ahead again when he goes on.
	var tilt := _LEVEL - asin(player.camera.aim().y)
	_hands.lean(&"look_down", &"look_up", 0.0 if absf(tilt) < 0.12 else clampf(tilt, -0.6, 0.6))


func stop() -> void:
	for action: StringName in [
		&"move_left",
		&"move_right",
		&"move_forward",
		&"move_back",
		&"look_left",
		&"look_right",
		&"look_up",
		&"look_down"
	]:
		_hands.release(action)
	_still_for = 0.0


func _notice_obstacles(player: Player, delta: float) -> void:
	_detour_left -= delta
	_still_for = _still_for + delta if player.locomotion.speed() < 0.35 else 0.0
	if _still_for > _STUCK_AFTER:
		_still_for = 0.0
		_detour_left = _DETOUR_TIME
		_detour_side = -_detour_side
