class_name BlowTuning
extends Resource
## One blow of the Diskos: how it is timed, how far it carries, what it does.

@export var animation: StringName = &"strike_1"

@export_group("Timing (seconds)")
@export var draw_back := 0.14
@export var swing := 0.12
@export var settle := 0.3
## How soon after the swing begins the next blow may follow.
@export var chain_after := 0.14

@export_group("Effect")
@export var damage := 34.0
## Seconds the victim reels.
@export var stagger := 0.35
## Metres the step into the blow covers.
@export var lunge := 0.9
## Seconds the world holds its breath when the blade bites.
@export_range(0.0, 0.12) var hit_stop := 0.045
@export_range(0.0, 1.0) var shake := 0.18


func duration() -> float:
	return draw_back + swing + settle
