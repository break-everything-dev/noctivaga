extends Episode
## The knoll outside the Circle, where he sees the Pyramid for the first time.
##
## The picture turns there by itself, for the length of a sentence, because nobody should leave
## without having seen it. Whoever touches the controls has them back at once.

const _LONGEST := 7.5
const _HAND := 0.35

@export var knoll: StoryArea
@export var view: Landmark
## Where the way goes on: the picture comes back to it.
@export var onward: Node3D
## Seconds the music for it lasts.
@export var piece := 27.0


func _prepare() -> void:
	knoll.reached.connect(_on_knoll_reached)


func _on_knoll_reached() -> void:
	if chapter.has_told(&"turn_back"):
		return
	var player := chapter.player
	Speech.caption(&"caption.crowd_far", view)
	Audio.hush(0.55, 2.0)
	Audio.music(&"turn_back", 1.0)
	chapter.get_tree().create_timer(piece, false).timeout.connect(chapter.resume_music)
	chapter.tell_once(&"turn_back")
	Events.landmark_seen.emit(view.id)
	player.lock(&"behold", true)
	player.camera.show_point(view.global_position, _LONGEST)
	var left := _LONGEST
	while left > 0.0 and player.camera.is_showing() and not _is_hand_on_controls():
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	if left <= 0.0:
		player.camera.show_point(onward.global_position, 1.8, 1.4)
	player.unlock(&"behold")
	Audio.hush(0.0, 5.0)
	chapter.aim_for(&"objective.reach_first_fire")


func _is_hand_on_controls() -> bool:
	var stick := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	return stick.length() > _HAND and Input.is_anything_pressed()
