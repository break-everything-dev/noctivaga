class_name CreatureTuning
extends Resource
## What all creatures have in common: how heavy they are and how often they think. Each kind adds
## its own numbers in a class of its own; the values are in data/tuning/creatures/.

@export_group("Movement")
## Metres per second at ease and in a hurry.
@export var walk_speed := 2.0
@export var run_speed := 5.0
## How hard it pushes off and brakes, in m/s2. Low numbers read as weight.
@export var acceleration := 6.0
@export var braking := 10.0
## Degrees per second it can turn on the spot.
@export var turn_rate := 220.0
## Sideways grip in m/s2. At speed v it can turn no faster than grip / v, which makes arcs.
@export var grip := 16.0
## Share of its speed it keeps in the sharpest turns.
@export_range(0.05, 1.0) var corner_speed := 0.35
@export var gravity := 22.0
## Steeper ground than this is a wall to it, in degrees.
@export_range(20.0, 80.0) var steepest := 52.0

@export_group("Posture")
## Degrees of lean for each m/s2 of sideways push, and the most.
@export var lean := 1.1
@export var most_lean := 16.0
## Degrees it dips or rears for each m/s2 of braking or pushing off.
@export var pitch := 0.5
## How much the body follows the slope of the ground: 1 for four legs, little for two.
@export_range(0.0, 1.0) var slope_following := 0.2
## Seconds for posture to settle.
@export var posture_time := 0.22

@export_group("Animation")
## How much brighter the eyes burn while a blow is on its way.
@export var tell_glare := 9.0
## The light they cast then: energy for each step of glare, metres, and colour.
@export var glow_energy := 0.1
@export var glow_range := 2.6
@export var glow_colour := Color(0.74, 0.86, 0.84)
## Metres from the Wanderer within which its edge is drawn pale and its eyes shine, so that he can
## see what he fights. 0 for what is better not seen.
@export var outline_range := 0.0
@export_range(0.0, 1.0) var outline_strength := 0.45
@export var near_glare := 3.0
## The walking animations and the speed in m/s each was made for. Corrected by
## data/tuning/anim_speeds.json, which the art pipeline measures.
@export var gaits: Dictionary[StringName, float] = {&"idle": 0.0, &"walk": 2.0}
## Metres between two footfalls at walking and running speed.
@export var stride_walk := 0.9
@export var stride_run := 1.8
## Sound of a footfall. Empty for things that make none.
@export var step_sound: StringName = &""

@export_group("Mind")
@export_range(4.0, 20.0) var thoughts_per_second := 10.0
## Beyond this distance from the Wanderer, a creature at peace thinks four times less often.
@export var far_away := 70.0
