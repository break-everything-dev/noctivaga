class_name GiantState
extends CreatureState
## Shared ground of the Giant's states.

@onready var giant := owner as Giant
@onready var tuning := giant.tuning as GiantTuning


func exit() -> void:
	giant.stoop(0.0)


func go_by_awareness() -> bool:
	match giant.senses.state:
		Senses.Awareness.HUNTING:
			return go(&"Chase")
		Senses.Awareness.UNEASY, Senses.Awareness.SEEKING:
			return go(&"Search")
	return go(&"Work")
