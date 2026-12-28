class_name CameraTuning
extends Resource
## Every number of the camera rig. Edit data/tuning/camera/rig.tres.

@export var modes: Dictionary[StringName, CameraMode] = {}

@export_group("Look")
## Degrees per pixel of mouse movement at sensitivity 1.
@export var mouse_speed := 0.09
## Degrees per second at full stick.
@export var stick_speed := Vector2(170.0, 115.0)
## Curve of the stick: above 1 is finer near the centre.
@export var stick_curve := 1.7
## Seconds for the stick to reach full turning speed.
@export var stick_ramp := 0.12
@export var lowest_pitch := -62.0
@export var highest_pitch := 48.0

@export_group("Follow")
## Seconds the camera trails behind the body, sideways and in height. Height is slower, so that
## steps and rubble do not shake the picture.
@export var follow_time := 0.07
@export var climb_time := 0.18
## Degrees per second it swings behind him on a pad when the stick rests.
@export var pad_follow_speed := 28.0
@export var pad_follow_delay := 1.2

@export_group("Obstacles")
@export var radius := 0.22
@export var closest := 0.55
@export var pull_in_time := 0.05
@export var let_out_time := 0.45
## Seconds of clear space before it moves out again, so that a row of posts does not pump it.
@export var let_out_delay := 0.25
## Feelers left and right of the camera that make it give way before it must: the angle in
## degrees and how far each one may pull the camera in (1 is as far as a real obstacle).
@export var feelers: Dictionary[float, float] = {11.0: 0.85, 24.0: 0.55, 40.0: 0.25}

@export_group("Assistance")
@export var framing_time := 0.55
## Threats nearer than this may turn the view.
@export var threat_range := 16.0
## Degrees off centre at which a threat still counts as in view.
@export var threat_angle := 34.0
## Degrees per second at full assist.
@export var threat_speed := 95.0
## Seconds after the last look input before anything turns the view by itself.
@export var hands_off_time := 0.45

@export_group("Life")
## Degrees.
@export var sway := 0.22
@export var sway_rate := 0.19
@export var shake_angle := 2.2
@export var shake_rate := 17.0
@export var shake_fade := 1.5
## Metres at which a shake can still be felt.
@export var shake_reach := 45.0
