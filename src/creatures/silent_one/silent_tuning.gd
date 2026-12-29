class_name SilentTuning
extends CreatureTuning
## Every number of the Silent Ones. Edit data/tuning/creatures/silent_one.tres.
##
## They must never be faster than a man who walks away in the dark, and always faster than one who
## runs. That is the whole fairness of them, and the whole horror.

@export_group("Regard")
## Seconds it stands and looks before it comes.
@export var regard_time := 2.6
## The same when somebody runs.
@export var startled_time := 1.0
## Seconds without a sign after which it turns back to its way.
@export var interest_time := 5.0

@export_group("Approach")
## Speed towards something it has noticed. Less than a man makes crouching or at a slow walk.
@export var approach_speed := 1.15
## Speed towards a light. Less than a man makes at a jog.
@export var certain_speed := 3.2
## Speed towards whoever runs. More than a man makes at a sprint. He is safe from it as soon as he
## walks.
@export var rush_speed := 7.0
## How much harder it pushes off, brakes and turns then.
@export var rush_urgency := 4.5
## Seconds it looks ahead. It does not follow a runner: it goes to where he is going to be.
@export var foresight := 3.5

@export_group("Grasp")
## Metres at which it reaches out.
@export var grasp_range := 2.2
## Seconds it takes to close its reach. Multiplied by the difficulty. Whoever is farther away
## than [member escape_range] by then is free.
@export var grasp_time := 1.9
@export var escape_range := 3.0
## The same for somebody who runs: it keeps up with him.
@export var rush_escape_range := 5.5
@export var grasp_speed := 0.5
## Seconds it stands still after someone has slipped away.
@export var pause_after := 1.6

@export_group("Presence")
## Metres at which sound begins to leave the world, and at which it is gone.
@export var hush_from := 26.0
@export var hush_full := 5.0
@export_range(0.0, 1.0) var hush_most := 0.94
@export_range(0.0, 1.0) var dread_most := 0.9
## Dread of being hunted by one, however far it still is.
@export_range(0.0, 1.0) var dread_hunted := 0.75
## Metres at which the Wanderer says something about it, and seconds between two remarks.
@export var remark_range := 17.0
@export var remark_rest := 45.0
