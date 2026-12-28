class_name BalanceTuning
extends Resource
## Difficulty levels and the reach of the assists (GDD, section 8).

@export var levels: Dictionary[StringName, DifficultyTuning] = {}
## Detection speed at full stealth forgiveness, relative to the difficulty.
@export_range(0.0, 1.0) var most_forgiving_detection := 0.35
## Seconds added to the rhythm window at full rhythm forgiveness.
@export_range(0.0, 0.3) var extra_word_window := 0.15
