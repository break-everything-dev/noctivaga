class_name RoadLine
extends Control
## The whole journey as one engraved line with a mark for every chapter. The ember stands at the
## chapter in question; the marks behind it are cut full, those ahead are hollow.

const _MARK := Vector2(5.0, 17.0)

## Number of the mark at which the ember stands; fractions are places between two marks.
var place := 0.0:
	set(value):
		place = value
		queue_redraw()
## Marks up to here are cut full.
var reached := 0
var marks := 9
var has_ember := true


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	marks = Game.chapter_ids().size()


func mark_at(index: float) -> Vector2:
	var margin := size.x / (marks * 2.0)
	return Vector2(margin + (size.x - margin * 2.0) * index / maxf(marks - 1, 1.0), size.y / 2.0)


func _draw() -> void:
	var middle := size.y / 2.0
	Look.engrave(self, Vector2(0.0, middle), Vector2(size.x, middle), true)
	for index in marks:
		var at := mark_at(index)
		var box := Rect2(at - Vector2(_MARK.x / 2.0, _MARK.y), _MARK)
		var is_full := index <= reached
		draw_rect(box, Look.color(self, &"text" if is_full else &"ground_deep"))
		draw_rect(box, Look.color(self, &"text" if is_full else &"line_strong"), false, 1.5)
	if has_ember:
		Ember.paint(self, mark_at(place), 8.0)
