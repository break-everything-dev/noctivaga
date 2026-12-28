extends Episode
## The knoll outside the Circle, where he turns round and sees the Pyramid for the first time.
##
## The player may find the view for himself. Whoever walks on without looking has his head
## turned for him, because nobody should leave without having seen it.

const _LANDMARK := &"turn_back"
const _GLANCE := 7.5
## Seconds the music for it lasts.
const _PIECE := 27.0

@export var knoll: StoryArea
@export var beyond: StoryArea
@export var look_back: Node3D


func _prepare() -> void:
	knoll.reached.connect(_on_knoll_reached)
	beyond.reached.connect(_on_beyond_reached)
	Events.landmark_seen.connect(_on_landmark_seen)


func _on_knoll_reached() -> void:
	Speech.caption(&"caption.crowd_far", look_back)
	chapter.teach(&"tutorial.frame")


func _on_landmark_seen(id: StringName) -> void:
	if id == _LANDMARK and not chapter.has_told(&"turn_back"):
		_behold()


func _on_beyond_reached() -> void:
	if chapter.has_told(&"turn_back"):
		return
	var seq := chapter.sequence()
	_behold()
	await seq.shot(look_back, _GLANCE, 2.4)
	seq.finish()


func _behold() -> void:
	Audio.hush(0.55, 2.0)
	Audio.music(&"turn_back", 1.0)
	chapter.get_tree().create_timer(_PIECE, false).timeout.connect(chapter.resume_music)
	await chapter.tell_once(&"turn_back")
	Audio.hush(0.0, 5.0)
	chapter.aim_for(&"objective.reach_first_fire")
