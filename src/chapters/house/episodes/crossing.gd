extends Episode
## Two Humpt Men cross the way in front of him, near, on business of their own. They are the only
## ones in this chapter: nothing else lives this close to the House, and the House needs no help.

@export var start: StoryArea
@export var errands: Array[CreatureErrand] = []


func _prepare() -> void:
	start.reached.connect(_on_start_reached)
	for errand in errands:
		errand.finished.connect(_on_gone.bind(errand.creature))


func _wake() -> void:
	for errand in errands:
		errand.creature.set_dormant(true)


func _on_start_reached() -> void:
	for errand in errands:
		errand.creature.set_dormant(false)
		errand.set_out()
	Audio.sfx(&"humpt_mutter", errands[0].creature)
	Speech.caption(&"caption.humpt_grunt", errands[0].creature)


func _on_gone(creature: Creature) -> void:
	creature.set_dormant(true)
