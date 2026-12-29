class_name CameraRig
extends Node3D
## The camera over the Wanderer's shoulder.
##
## Look input turns it directly, without smoothing, because delay there is felt as illness. All
## the softness is in how it follows, how far it stays back and what it gives way to.

const _SPRINT_PACE := 1.08

@export var tuning: CameraTuning

var _yaw := 0.0
var _pitch := -8.0
var _pivot := Vector3.ZERO
var _pivot_speed := Vector3.ZERO
var _stick_ramp := 0.0
var _since_look := INF
var _shown := Vector3.ZERO
var _shown_left := 0.0
var _shown_time := 1.0
## The mode as it is now, somewhere between two of the saved ones.
var _held := CameraMode.new()
var _handover_from: Transform3D
var _handover_fov := 0.0
var _handover_left := 0.0
var _handover_time := 1.0

@onready var camera: Camera3D = %Camera
@onready var _player := owner as Player
@onready var _obstacles: CameraObstacles = %Obstacles
@onready var _shake: CameraShake = %Shake
@onready var _landmarks: LandmarkFocus = %LandmarkFocus
@onready var _ears: AudioListener3D = %Ears


func _ready() -> void:
	top_level = true
	# The rig follows interpolated positions itself, every rendered frame.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_adopt(tuning.modes[&"explore"], 1.0)
	_obstacles.setup(tuning, _player)
	_shake.setup(tuning)
	_ears.make_current()
	camera.attributes = Picture.attributes()


func _process(delta: float) -> void:
	_since_look += delta
	_read_look(delta)
	_assist(delta)
	var mode := tuning.modes[_choose_mode()]
	_adopt(mode, 1.0 - exp(-3.0 * delta / mode.blend_time))
	_follow(delta)
	_place(delta)


# --- Used by others ---


## Heading in radians, as [member Node3D.rotation].y.
func yaw() -> float:
	return deg_to_rad(_yaw)


## Flat direction of the view.
func forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, yaw())


## Direction of the view including up and down.
func aim() -> Vector3:
	return Basis.from_euler(Vector3(deg_to_rad(_pitch), yaw(), 0.0)) * Vector3.FORWARD


## Turns the view by a little, in radians, on behalf of someone else than the player.
func nudge(turn: float) -> void:
	_yaw += rad_to_deg(turn)


## Turns to a point by itself and stays on it for some seconds. [param time] is how slowly it
## turns. The player's own hand ends it at once.
func show_point(point: Vector3, seconds: float, time: float = 2.2) -> void:
	_shown = point
	_shown_left = seconds
	_shown_time = time
	_since_look = INF


func is_showing() -> bool:
	return _shown_left > 0.0


## Goes to its place behind the body at once.
func snap_behind() -> void:
	_yaw = rad_to_deg(_player.rotation.y)
	_pitch = -8.0
	_pivot = _wanted_pivot()
	_pivot_speed = Vector3.ZERO
	_obstacles.reset(_held.distance)
	_place(0.0)


## Becomes the camera of the screen again, travelling from where [param other] is. With null it
## cuts.
func take_over(other: Camera3D, seconds: float = 0.9) -> void:
	if other != null:
		_handover_from = other.global_transform
		_handover_fov = other.fov
		_handover_left = seconds
		_handover_time = seconds
	else:
		_handover_left = 0.0
	camera.make_current()


# --- Look ---


func _read_look(delta: float) -> void:
	var speed := _held.look_factor
	var flip := Vector2(
		-1.0 if Settings.get_value(&"controls.invert_x") else 1.0,
		-1.0 if Settings.get_value(&"controls.invert_y") else 1.0
	)
	var mouse := _player.input.take_mouse_motion() * tuning.mouse_speed
	mouse *= Settings.get_value(&"controls.mouse_sensitivity") as float
	var stick := _player.input.look_stick()
	var push := stick.length()
	_stick_ramp = move_toward(_stick_ramp, 1.0 if push > 0.0 else 0.0, delta / tuning.stick_ramp)
	if push > 0.0:
		stick = stick / push * pow(push, tuning.stick_curve) * _stick_ramp * delta
		stick *= tuning.stick_speed * (Settings.get_value(&"controls.pad_sensitivity") as float)
	var turn := (mouse + stick) * flip * speed
	if turn.length_squared() > 0.0:
		_since_look = 0.0
		_yaw = wrapf(_yaw - turn.x, -180.0, 180.0)
		_pitch = clampf(_pitch - turn.y, tuning.lowest_pitch, tuning.highest_pitch)


## Everything that turns the view by itself. The player's own hand always wins.
func _assist(delta: float) -> void:
	if _landmarks.update(_player.input.wants(&"frame"), camera, delta):
		_turn_towards(_landmarks.point(), tuning.framing_time, delta)
		return
	if _shown_left > 0.0:
		_shown_left = 0.0 if _since_look < 1.0 else _shown_left - delta
		_turn_towards(_shown, _shown_time, delta)
		return
	if _since_look < tuning.hands_off_time or _player.is_locked():
		return
	var threat := _threat()
	if threat != null:
		_keep_in_view(threat.global_position, delta)
	elif _player.input.is_pad and _since_look > tuning.pad_follow_delay:
		_swing_behind(delta)


func _turn_towards(point: Vector3, time: float, delta: float) -> void:
	var offset := point - camera.global_position
	var weight := 1.0 - exp(-3.0 * delta / time)
	var wanted_yaw := atan2(-offset.x, -offset.z)
	var wanted_pitch := rad_to_deg(atan2(offset.y, Vector2(offset.x, offset.z).length()))
	_yaw = rad_to_deg(lerp_angle(yaw(), wanted_yaw, weight))
	wanted_pitch = clampf(wanted_pitch, tuning.lowest_pitch, tuning.highest_pitch)
	_pitch = lerpf(_pitch, wanted_pitch, weight)


## Turns only as far as needed to bring the threat into the picture, never onto it.
func _keep_in_view(point: Vector3, delta: float) -> void:
	var offset := point - _pivot
	var error := rad_to_deg(angle_difference(yaw(), atan2(-offset.x, -offset.z)))
	var excess := absf(error) - tuning.threat_angle
	if excess <= 0.0:
		return
	var strength := Settings.get_value(&"controls.aim_assist") as float
	var pace := tuning.threat_speed * strength * smoothstep(0.0, 25.0, excess)
	_yaw += signf(error) * minf(pace * delta, excess)


func _threat() -> Node3D:
	return _player.hunters.most_urgent(_player.global_position, tuning.threat_range)


func _swing_behind(delta: float) -> void:
	var motion := _player.locomotion.flat_velocity
	if motion.length() < 1.0:
		return
	var error := angle_difference(yaw(), atan2(-motion.x, -motion.z))
	# Running at the camera gives no hint of which way to turn, so it stays.
	if absf(error) < 2.4:
		_yaw += tuning.pad_follow_speed * clampf(error, -1.0, 1.0) * delta


# --- Place ---


func _choose_mode() -> StringName:
	if _player.is_listening():
		return &"listen"
	if _player.stones.is_aiming():
		return &"aim"
	if _player.bond.is_carrying():
		return &"carry"
	if _player.stance == Player.Stance.CROUCH:
		return &"crouch"
	if _threat() != null:
		return &"combat"
	if _player.locomotion.speed() > _player.tuning.jog_speed * _SPRINT_PACE:
		return &"sprint"
	return &"hand" if _player.bond.is_holding_hand() else &"explore"


func _adopt(mode: CameraMode, weight: float) -> void:
	_held.distance = lerpf(_held.distance, mode.distance, weight)
	_held.height = lerpf(_held.height, mode.height, weight)
	_held.shoulder = lerpf(_held.shoulder, mode.shoulder, weight)
	_held.fov_offset = lerpf(_held.fov_offset, mode.fov_offset, weight)
	_held.look_factor = lerpf(_held.look_factor, mode.look_factor, weight)


func _wanted_pivot() -> Vector3:
	return _player.get_global_transform_interpolated().origin + Vector3.UP * _held.height


func _follow(delta: float) -> void:
	var target := _wanted_pivot()
	for axis in 3:
		var time := tuning.climb_time if axis == Vector3.AXIS_Y else tuning.follow_time
		var spring := Springs.damp(_pivot[axis], target[axis], _pivot_speed[axis], time, delta)
		_pivot[axis] = spring.x
		_pivot_speed[axis] = spring.y


func _place(delta: float) -> void:
	var sway := _shake.offset(_player.pull.dread, delta)
	var turn := Basis.from_euler(
		Vector3(deg_to_rad(_pitch + sway.x), deg_to_rad(_yaw + sway.y), deg_to_rad(sway.z))
	)
	var shoulder := _obstacles.shoulder_point(_pivot, turn.x * _held.shoulder)
	var distance := _obstacles.distance(shoulder, _yaw, _pitch, _held.distance, delta)
	var place := Transform3D(turn, shoulder + turn.z * distance)
	var fov := (Settings.get_value(&"video.field_of_view") as float) + _held.fov_offset
	if _handover_left > 0.0:
		_handover_left -= delta
		var weight := smoothstep(0.0, 1.0, 1.0 - _handover_left / _handover_time)
		place = _handover_from.interpolate_with(place, weight)
		fov = lerpf(_handover_fov, fov, weight)
	camera.global_transform = place
	camera.fov = fov
	_player.animator.fade_near(place.origin.distance_to(_pivot))
	# He hears with his own ears, but left and right are those of the picture.
	_ears.global_transform = Transform3D(turn, place.origin.lerp(_pivot, 0.7))
