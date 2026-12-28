class_name GiantTuning
extends CreatureTuning
## Every number of the Giants. Edit data/tuning/creatures/giant.tres.

@export_group("Work")
## Seconds he stays at each place of his round.
@export var work_time := Vector2(4.0, 8.0)

## Degrees below the horizon at which he looks as he goes. What is right at his feet he misses.
@export var gaze_down := 11.0

@export_group("Search")
@export var search_speed := 2.0
## Seconds he stoops and looks at the place where something was.
@export var stoop_time := 3.6
## How far down and forward his head comes when he stoops, in metres.
@export var stoop_drop := 2.7
@export var stoop_reach := 1.3
## Degrees his head sweeps to each side while he looks.
@export var sweep := 38.0
## Places he looks at before he shrugs and goes back to work.
@export var searches := 2

@export_group("Tread")
## Shake of the ground under his feet, 0 to 1, and how far his steps are felt.
@export var step_shake := 0.3
@export var step_reach := 38.0

@export_group("Swing")
@export var swing_reach := 5.2
@export var swing_tell := 1.3
## Seconds before the blow from which he no longer turns with his prey.
@export var aim_locked := 0.6
@export var swing_time := 0.28
@export var swing_damage := 46.0
@export var swing_stagger := 0.9
@export var swing_recovery := 2.1
@export var swing_shake := 0.6
@export var blow_spacing := 1.0
@export var unseen_tell := 1.3
## Seconds the Roar makes him reel.
@export var reel_time := 3.2
