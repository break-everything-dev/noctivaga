class_name Wordmark
extends Control
## The name of the game, drawn for it (tools/ui/draw_marks.py). The I stands exactly in the middle,
## and wherever the name appears a light stands above the I.

const _LETTERS := preload("res://assets/ui/wordmark.svg")

var tint := Color.WHITE:
	set(value):
		tint = value
		queue_redraw()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	accessibility_name = "Noctivaga"


## Height that belongs to a width.
static func height_for(wide: float) -> float:
	return wide * _LETTERS.get_height() / _LETTERS.get_width()


func _draw() -> void:
	var wide := minf(size.x, size.y * _LETTERS.get_width() / _LETTERS.get_height())
	var box := Vector2(wide, height_for(wide))
	draw_texture_rect(_LETTERS, Rect2((size - box) / 2.0, box), false, tint)
