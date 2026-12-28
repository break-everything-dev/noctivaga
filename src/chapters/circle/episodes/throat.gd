extends Episode
## The Throat: a cleft with no light in it at all. Here he learns what the Diskos costs.
##
## Small eyes watch from the foot of the walls. They do nothing but be there, and go out when the
## light comes. Far ahead something bays for the first time.

const _DARK_FOR := 3.5

@export var mouth: StoryArea
@export var middle: StoryArea
## Where the first baying comes from.
@export var far_away: Node3D


func _prepare() -> void:
	mouth.reached.connect(_on_mouth_reached)
	middle.reached.connect(_on_middle_reached)


func _on_mouth_reached() -> void:
	await chapter.pause_for(_DARK_FOR)
	chapter.tell_once(&"diskos_lit")


func _on_middle_reached() -> void:
	Audio.sfx(&"hound_howl", far_away)
	Speech.caption(&"caption.hound_bay", far_away)
	await chapter.pause_for(4.0)
	chapter.teach(&"tutorial.charge")
