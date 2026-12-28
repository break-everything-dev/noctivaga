class_name ChoiceRow
extends OptionRow
## One of several. Arrows stand at both sides, and small marks beneath show how many there are and
## which one holds.

const _ARROW := 9.0


func value_text() -> String:
	return tr(StringName("option.%s" % value()))


func adjust(direction: int) -> void:
	var options := spec["options"] as Array
	set_to(options[posmod(options.find(value()) + direction, options.size())])


func _draw_value(box: Rect2) -> void:
	var ink := Look.color(self, &"text")
	var middle := box.get_center() - Vector2(0.0, 1.0)
	_write(value_text(), middle, box.size.x - 84.0, ink, Look.TEXT_STRONG)
	for side: float in [-1.0, 1.0]:
		var tip := Vector2(middle.x + side * (box.size.x / 2.0 - 12.0), middle.y + 1.0)
		var tint := Look.color(self, &"text" if has_focus() else &"line_strong")
		draw_polyline(
			[
				tip + Vector2(-side * _ARROW, -_ARROW),
				tip,
				tip + Vector2(-side * _ARROW, _ARROW),
			],
			tint,
			3.0,
			true
		)
	var options := spec["options"] as Array
	for index in options.size():
		var at := Vector2(
			middle.x + (index - (options.size() - 1) / 2.0) * 18.0, box.get_center().y + 24.0
		)
		var is_chosen: bool = options[index] == value()
		var high := 7.0 if is_chosen else 4.0
		var tint := ink if is_chosen else Look.color(self, &"line_strong")
		draw_line(at - Vector2(0.0, high), at, tint, 4.0 if is_chosen else 2.0)


func _click(at: Vector2, is_down: bool) -> void:
	if is_down and value_box().has_point(at):
		adjust(-1 if at.x < value_box().position.x + value_box().size.x * 0.3 else 1)
