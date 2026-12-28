class_name RoadMark
extends BaseButton
## One chapter on the road of [ChaptersScreen]. The road draws the mark; this makes it something to
## stand on and to press.

var is_open := false


func _init(chapter_name: String) -> void:
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	accessibility_name = chapter_name


func _ready() -> void:
	mouse_entered.connect(_on_pointed)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func ember_point() -> Vector2:
	return global_position + size / 2.0


func _draw() -> void:
	if not has_focus():
		return
	# A line down to the words that belong to this mark.
	var foot := Vector2(size.x / 2.0, size.y / 2.0)
	draw_line(foot + Vector2(0, 14), Vector2(foot.x, size.y), Look.color(self, &"ember"), 2.0)


func _on_pointed() -> void:
	if InputWatch.is_pointing:
		grab_focus()
