class_name Band
extends MarginContainer
## A strip across the whole screen between two engraved lines. Questions stand on it instead of in
## a box.

const _HIGH := 44
const _WIDE := 900.0


func _init(content: Control) -> void:
	set_anchors_and_offsets_preset(PRESET_HCENTER_WIDE)
	grow_vertical = GROW_DIRECTION_BOTH
	for side: String in ["margin_top", "margin_bottom"]:
		add_theme_constant_override(side, _HIGH)
	for side: String in ["margin_left", "margin_right"]:
		add_theme_constant_override(side, 2 * _HIGH)
	content.custom_minimum_size.x = _WIDE
	content.size_flags_horizontal = SIZE_SHRINK_CENTER
	add_child(content)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _draw() -> void:
	# What lies beneath steps back.
	var above := Rect2(-global_position, get_viewport_rect().size)
	draw_rect(above, Color(0, 0, 0, 0.5))
	draw_rect(Rect2(Vector2.ZERO, size), Look.color(self, &"ground_deep"))
	for y: float in [0.0, size.y]:
		Look.engrave(self, Vector2(0.0, y), Vector2(size.x, y), true)
