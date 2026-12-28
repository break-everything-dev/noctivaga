class_name HintButton
extends BaseButton
## A line at the foot of a screen that names a button and what it does here. It can also be
## clicked, so everything a key does can be done with the mouse alone.

const _FONT_SIZE := Look.SMALL
const _GLYPH := 34.0
const _GAP := 10.0

## The action it stands for, for example [code]&"ui_cancel"[/code].
var action := &""
var text_id := &""


func _init(shown_action: StringName, shown_text_id: StringName, deed: Callable) -> void:
	action = shown_action
	text_id = shown_text_id
	# Keys reach it through the action itself, so it takes no part in moving about.
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	pressed.connect(deed)


func _ready() -> void:
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	accessibility_name = tr(text_id)
	Events.input_device_changed.connect(func(_is_pad: bool) -> void: _refresh())


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


## The same button now does something else.
func rename(new_text_id: StringName) -> void:
	text_id = new_text_id
	accessibility_name = tr(text_id)
	_refresh()


func _get_minimum_size() -> Vector2:
	var wide := Look.TEXT.get_string_size(tr(text_id), HORIZONTAL_ALIGNMENT_LEFT, -1, _FONT_SIZE).x
	for glyph in _glyphs():
		wide += glyph.width(_GLYPH) + _GAP
	return Vector2(ceilf(wide) + 4.0, 48.0)


func _draw() -> void:
	var ink := Look.color(self, &"text" if is_hovered() else &"text_quiet")
	var x := 0.0
	for glyph in _glyphs():
		glyph.paint(
			self, Vector2(x, (size.y - _GLYPH) / 2.0), _GLYPH, ink, Look.color(self, &"ground_deep")
		)
		x += glyph.width(_GLYPH) + _GAP
	var base := size.y / 2.0 + _FONT_SIZE * 0.34
	draw_string(
		Look.TEXT, Vector2(x, base), tr(text_id), HORIZONTAL_ALIGNMENT_LEFT, -1, _FONT_SIZE, ink
	)
	if is_hovered():
		draw_line(
			Vector2(x, base + 8.0), Vector2(size.x, base + 8.0), Look.color(self, &"ember"), 2.0
		)


func _glyphs() -> Array[Glyph]:
	return Glyph.for_action(action, InputWatch.is_pad)


func _refresh() -> void:
	update_minimum_size()
	queue_redraw()
