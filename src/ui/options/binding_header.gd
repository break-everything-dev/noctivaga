class_name BindingHeader
extends Control
## Names the two columns of the page of controls.


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	resized.connect(_make_room)
	_make_room()


## The names may need two lines.
func _make_room() -> void:
	var room := size.x * BindingRow.VALUE_SHARE_OF_TWO / 2.0
	var high := 0.0
	for id: StringName in [&"binding.keyboard", &"binding.pad"]:
		var box := Look.TEXT.get_multiline_string_size(
			tr(id), HORIZONTAL_ALIGNMENT_CENTER, maxf(room, 100.0), Look.SMALL, 2
		)
		high = maxf(high, box.y)
	custom_minimum_size.y = high + 12.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _draw() -> void:
	var wide := size.x * BindingRow.VALUE_SHARE_OF_TWO
	var box := Rect2(size.x - wide, 0.0, wide, size.y)
	var names: PackedStringArray = [tr(&"binding.keyboard"), tr(&"binding.pad")]
	for column in 2:
		var cell := BindingRow.cell_box(box, column)
		draw_multiline_string(
			Look.TEXT,
			Vector2(cell.position.x, 22.0),
			names[column],
			HORIZONTAL_ALIGNMENT_CENTER,
			cell.size.x,
			Look.SMALL,
			2,
			Look.color(self, &"text_quiet")
		)
