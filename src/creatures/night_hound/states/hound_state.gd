class_name HoundState
extends CreatureState
## Shared ground of the Night-Hound's states.

@onready var hound := owner as NightHound
@onready var tuning := hound.tuning as HoundTuning


## Back to whatever its senses call for.
func go_by_awareness() -> bool:
	match hound.senses.state:
		Senses.Awareness.HUNTING:
			return go(&"Hunt")
		Senses.Awareness.UNEASY, Senses.Awareness.SEEKING:
			return go(&"Track")
	return go(&"Roam")
