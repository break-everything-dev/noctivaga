class_name BodyLean
extends RefCounted
## Leans the body into turns and into speed. A few degrees are enough to give it weight.

const _MOST_ROLL := 9.0
const _MOST_PITCH := 7.0
const _ROLL_PER_TURN := 1.5
const _PITCH_PER_PUSH := 0.35
const _TIME := 0.16

var _tuning: PlayerTuning
var _roll := Vector2.ZERO
var _pitch := Vector2.ZERO
var _last_heading := 0.0
var _last_speed := 0.0


func setup(tuning: PlayerTuning) -> void:
	_tuning = tuning


func update(motion: Locomotion, heading: float, delta: float) -> void:
	if delta <= 0.0:
		return
	var speed := motion.speed()
	var turning := angle_difference(_last_heading, heading) / delta
	var push := (speed - _last_speed) / delta
	_last_heading = heading
	_last_speed = speed
	var pace := speed / _tuning.sprint_speed
	var roll := clampf(turning * _ROLL_PER_TURN * pace, -_MOST_ROLL, _MOST_ROLL)
	var pitch := clampf(push * _PITCH_PER_PUSH, -_MOST_PITCH, _MOST_PITCH)
	_roll = Springs.damp(_roll.x, roll, _roll.y, _TIME, delta)
	_pitch = Springs.damp(_pitch.x, pitch, _pitch.y, _TIME, delta)


func basis() -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(-_pitch.x), 0.0, deg_to_rad(_roll.x)))
