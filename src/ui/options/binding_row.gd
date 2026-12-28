class_name BindingRow
extends OptionRow
## What a button does: one cell for keyboard and mouse, one for the pad. Left and right choose the
## cell, accept asks for a new button.

signal capture_requested(row: BindingRow, pad: bool)

const VALUE_SHARE_OF_TWO := 0.58

const _GLYPH := 40.0

## The chosen column is the same in every row, so moving up and down stays in it.
static var is_pad_column := false


func _init() -> void:
	super()
	value_share = VALUE_SHARE_OF_TWO


func _ready() -> void:
	super()
	# Moving from row to row can change the column of a row that is not in focus.
	focus_entered.connect(_describe)


func action() -> StringName:
	return BindingBook.action_of(key)


func value_text() -> String:
	var names := PackedStringArray()
	for event in Glyph.events_of(action(), is_pad_column):
		names.append(Glyph.from_event(event).spoken())
	return ", ".join(names) if not names.is_empty() else tr(&"binding.none")


func adjust(direction: int) -> void:
	is_pad_column = direction > 0
	Audio.sfx(&"ui_move")
	_describe()


func press() -> void:
	capture_requested.emit(self, is_pad_column)


func _draw_value(box: Rect2) -> void:
	for column in 2:
		var cell := cell_box(box, column)
		var is_here := has_focus() and (column == 1) == is_pad_column
		var ink := Look.color(self, &"text" if is_here else &"text_quiet")
		var glyphs: Array[Glyph] = []
		var wide := -8.0
		for event in Glyph.events_of(action(), column == 1):
			glyphs.append(Glyph.from_event(event))
			wide += glyphs[-1].width(_GLYPH) + 8.0
		if glyphs.is_empty():
			# Some actions do without a button on one side. Without any at all it is a warning.
			var is_lost := InputMap.action_get_events(action()).is_empty()
			var warning := Look.color(self, &"alarm" if is_lost else &"text_quiet")
			_write(tr(&"binding.none"), cell.get_center(), cell.size.x - 12.0, warning)
		var x := cell.get_center().x - wide / 2.0
		for glyph in glyphs:
			var at := Vector2(x, cell.get_center().y - _GLYPH / 2.0 - 2.0)
			glyph.paint(self, at, _GLYPH, ink, Look.color(self, &"ground_deep"))
			x += glyph.width(_GLYPH) + 8.0
		if is_here:
			var y := size.y - 3.0
			draw_line(
				Vector2(cell.position.x + 10.0, y),
				Vector2(cell.end.x - 10.0, y),
				Look.color(self, &"ember"),
				5.0
			)


func _click(at: Vector2, is_down: bool) -> void:
	if not value_box().has_point(at):
		return
	is_pad_column = at.x > value_box().get_center().x
	_describe()
	# On release: a press would be taken for the new button.
	if not is_down:
		press()


static func cell_box(box: Rect2, column: int) -> Rect2:
	return Rect2(box.position.x + box.size.x / 2.0 * column, 0.0, box.size.x / 2.0, box.size.y)
