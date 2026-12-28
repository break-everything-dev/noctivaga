class_name HumptState
extends CreatureState
## Shared ground of the Humpt Man's states.

@onready var man := owner as HumptMan
@onready var tuning := man.tuning as HumptTuning


func go_by_awareness() -> bool:
	match man.senses.state:
		Senses.Awareness.HUNTING:
			return go(&"Stalk")
		Senses.Awareness.UNEASY, Senses.Awareness.SEEKING:
			return go(&"Seek")
	return go(&"Loiter")


## Shields his eyes if it is too bright. Returns true if it was.
func shrink_from_light() -> bool:
	return go(&"Flinch") if man.dazzle() > tuning.dazzled_at else false
