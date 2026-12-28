class_name PlayerTuning
extends Resource
## Every number that decides how the Wanderer moves. Edit data/tuning/player/wanderer.tres.

@export_group("Speeds (m/s)")
@export var walk_speed := 2.2
@export var jog_speed := 4.2
@export var sprint_speed := 6.0
@export var crouch_speed := 1.4
@export var listen_speed := 0.9
@export var aim_speed := 1.6
@export var hand_speed := 3.4
@export var carry_speed := 1.9
## Stick deflection up to which he walks. Beyond it he breaks into a jog.
@export_range(0.0, 1.0) var jog_threshold := 0.62

@export_group("Weight")
## Seconds from standing to full speed. Short, because delay reads as disobedience.
@export var start_time := 0.15
## Seconds from jog to sprint.
@export var sprint_start_time := 0.4
## Seconds from full speed to standing. Longer than the start: this is where weight lives.
@export var stop_time := 0.2
@export var sprint_stop_time := 0.34
## Seconds to turn most of the way to a new direction, by speed.
@export var turn_time_slow := 0.065
@export var turn_time_fast := 0.15
## Share of the steering that follows the body instead of the stick at full sprint, which turns
## instant direction changes into arcs.
@export_range(0.0, 1.0) var sprint_commitment := 0.75
## Speed kept while reversing direction.
@export_range(0.0, 1.0) var reversal_speed := 0.35

@export_group("Ground")
@export var gravity := 22.0
@export var step_height := 0.36
## Steeper ground makes him stumble.
@export_range(0.0, 60.0) var stumble_angle := 40.0
## Ground steeper than this is a wall.
@export_range(0.0, 80.0) var wall_angle := 52.0
## Share of the speed lost when walking straight up ground at the stumble angle.
@export_range(0.0, 1.0) var climb_slowdown := 0.45
## How hard steep ground pulls him down, in m/s2.
@export var slide_acceleration := 9.0

@export_group("Falling")
## Seconds after leaving an edge in which he still counts as standing on it.
@export var coyote_time := 0.12
@export var air_control := 6.0
## Metres he can fall without harm.
@export var safe_fall := 4.5
@export var fall_damage_per_metre := 14.0

@export_group("Dodge")
@export var dodge_distance := 3.6
@export var dodge_time := 0.55
## Speed at the end of the roll, so that it flows into running.
@export var dodge_end_speed := 3.4
## Seconds of safety, starting with the roll.
@export var dodge_safe_time := 0.25
## Seconds after which the next action may cut the roll short.
@export var dodge_cancel_time := 0.42
@export var dodge_stamina := 20.0

@export_group("Stamina")
@export var stamina := 100.0
@export var sprint_cost := 13.0
@export var stamina_recovery := 24.0
@export var stamina_delay := 0.7
## Once empty, he cannot sprint until this much is back.
@export var second_wind := 25.0

@export_group("Vigour")
@export var vigour := 100.0
## Rest lets him recover up to this share without a fire-hole, so that no one is stuck at 1.
@export_range(0.0, 1.0) var recovery_ceiling := 0.45
@export var recovery_per_second := 5.0
@export var recovery_delay := 7.0
@export var hurt_time := 0.38
## Seconds of safety after a blow, so that a pack cannot land three at once.
@export var hurt_safe_time := 0.7

@export_group("Input")
## Seconds an action that comes too early is remembered.
@export var buffer_time := 0.2
## Seconds the strike button is held before it becomes the Roar.
@export var roar_hold_time := 0.28

@export_group("Stealth")
## Metres at which steps are heard on ordinary ground.
@export var walk_noise := 7.0
@export var jog_noise := 13.0
@export var sprint_noise := 22.0
@export var crouch_noise := 2.5
@export var dodge_noise := 11.0
@export var land_noise := 14.0
## Visibility when crouched.
@export_range(0.0, 1.0) var crouch_profile := 0.55
## Noise with her hand in his, relative to walking alone.
@export_range(0.0, 1.0) var hand_noise := 0.6
