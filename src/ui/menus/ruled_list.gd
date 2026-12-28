class_name RuledList
extends VBoxContainer
## A list that hangs on an engraved plumb line. The line is graduated like an instrument, with a
## longer mark beside every entry; the ember travels along it.

const _STEP := 16.0


func _init() -> void:
	add_theme_constant_override("separation", 2)
	size_flags_horizontal = SIZE_EXPAND_FILL
	sort_children.connect(queue_redraw)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _draw() -> void:
	var x := MenuItem.LINE_X
	Look.engrave(self, Vector2(x, 0.0), Vector2(x, size.y), true)
	var faint := Look.color(self, &"line")
	var y := _STEP
	while y < size.y - 4.0:
		draw_line(Vector2(x - 5.0, y), Vector2(x, y), faint, 1.0)
		y += _STEP
	for child in get_children():
		if child.has_method(&"ember_point") and (child as Control).visible:
			var at := (child.call(&"ember_point") as Vector2).y - global_position.y
			draw_line(
				Vector2(x - 12.0, at), Vector2(x, at), Look.color(self, &"line_strong"), 2.0
			)


## Adds an entry and returns it.
func add_item(text_id: StringName, action: Callable) -> MenuItem:
	var item := MenuItem.new(text_id, action)
	add_child(item)
	return item


## Joins the ends of the list, so that up from the first entry leads to the last.
func close_ring() -> void:
	var items: Array[Control] = []
	for child in get_children():
		var control := child as Control
		if control != null and control.focus_mode != FOCUS_NONE:
			items.append(control)
	if items.size() < 2:
		return
	for index in items.size():
		var next := items[(index + 1) % items.size()]
		items[index].focus_neighbor_bottom = items[index].get_path_to(next)
		next.focus_neighbor_top = next.get_path_to(items[index])
