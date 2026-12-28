class_name StoneTuning
extends Resource
## Numbers for throwing stones. Edit data/tuning/player/stones.tres.

@export var speed := 13.0
## Degrees added to the view, because people aim at things and not above them.
@export var lift := 14.0
@export var cooldown := 0.75
## Seconds between letting go of the button and the stone leaving the hand.
@export var release_delay := 0.16
@export var throw_time := 0.55
## Metres at which the first impact is heard.
@export var clatter := 24.0
## Loudness of each further bounce relative to the one before.
@export_range(0.0, 1.0) var bounce_loudness := 0.45
@export var bounces := 3
## Seconds without touching anything after which it has fallen into a pit.
@export var lost_after := 2.6
## Seconds of flight that the aiming arc shows. He cannot foresee everything, least of all in
## the dark.
@export var arc_time := 1.1
