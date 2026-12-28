class_name ToggleRow
extends OptionRow
## On or off. Both words are always there, and a mark stands beneath the one that holds.


func value_text() -> String:
	return tr(&"option.on" if value() else &"option.off")


func adjust(direction: int) -> void:
	set_to(direction > 0)


func press() -> void:
	set_to(not value())


func _draw_value(box: Rect2) -> void:
	for index in 2:
		var is_chosen := (index == 1) == (value() as bool)
		var middle := _middle(box, index)
		var ink := Look.color(self, &"text" if is_chosen else &"text_quiet")
		var font := Look.TEXT_STRONG if is_chosen else Look.TEXT
		_write(
			tr(&"option.on" if index == 1 else &"option.off"),
			middle,
			box.size.x / 2.0 - 16.0,
			ink,
			font
		)
		if is_chosen:
			var foot := middle + Vector2(0.0, 20.0)
			draw_line(foot - Vector2(17.0, 0.0), foot + Vector2(17.0, 0.0), ink, 4.0)


func _click(at: Vector2, is_down: bool) -> void:
	if is_down and value_box().has_point(at):
		set_to(at.x > value_box().get_center().x)


func _middle(box: Rect2, index: int) -> Vector2:
	return Vector2(box.position.x + box.size.x * (0.25 + 0.5 * index), box.get_center().y - 2.0)
