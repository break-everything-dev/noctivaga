class_name HouseTuning
extends Resource
## How the House of Silence draws people in. Edit data/tuning/creatures/house.tres.

@export_group("Reach")
## Metres at which it is first felt, and at which it is strongest.
@export var felt_from := 85.0
@export var strongest_at := 12.0
@export var strongest_pull := 1.15
@export_range(0.0, 1.0) var most_dread := 1.0

@export_group("Hold")
## Degrees from his view within which looking at the House counts as looking.
@export var gaze_angle := 32.0
## Seconds of looking until it has him, and seconds of looking away until it has not.
@export var hold_time := 5.0
@export var release_time := 3.0
## Share of the pull that is there even when he has never looked.
@export_range(0.0, 1.0) var pull_without_hold := 0.3

@export_group("The Word")
## Seconds in which it cannot take hold again after he has sent the true Word.
@export var word_rest := 8.0
