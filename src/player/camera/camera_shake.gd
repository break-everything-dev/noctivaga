class_name CameraShake
extends Node
## Breath and blows: the small motions that make the camera feel held by someone.
##
## Only the angle moves, never the place, because moving the place makes people ill. Both parts
## can be turned down to nothing in the comfort settings.

const _DREAD_SWAY := 3.0

var _tuning: CameraTuning
var _trauma := 0.0
var _time := 0.0
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_noise.frequency = 1.0
	Events.camera_shaken.connect(_on_camera_shaken)


func setup(tuning: CameraTuning) -> void:
	_tuning = tuning


## Pitch, yaw and roll to add, in degrees.
func offset(dread: float, delta: float) -> Vector3:
	_time += delta
	_trauma = move_toward(_trauma, 0.0, _tuning.shake_fade * delta)
	var breath := _tuning.sway * (Settings.get_value(&"comfort.camera_sway") as float)
	breath *= 1.0 + _DREAD_SWAY * dread
	var phase := _time * TAU * _tuning.sway_rate * (1.0 + dread)
	var sway := Vector3(sin(phase), 0.6 * sin(phase * 0.43), 0.3 * sin(phase * 0.71)) * breath
	# Squared, so that small knocks stay small and big ones are felt.
	var force := _trauma * _trauma * _tuning.shake_angle
	force *= Settings.get_value(&"comfort.camera_shake") as float
	var at := _time * _tuning.shake_rate
	var shake := Vector3(
		_noise.get_noise_2d(at, 0.0), _noise.get_noise_2d(at, 40.0), _noise.get_noise_2d(at, 80.0)
	)
	return sway + shake * force


func _on_camera_shaken(trauma: float, at: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var nearness := 1.0 - camera.global_position.distance_to(at) / _tuning.shake_reach
	_trauma = clampf(_trauma + trauma * clampf(nearness, 0.0, 1.0), 0.0, 1.0)
