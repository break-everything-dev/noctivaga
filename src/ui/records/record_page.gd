class_name RecordPage
extends Control
## One Record, set like a page of a book. It can be scrolled with keys, stick or wheel.

## About sixty-five letters, which is as far as an eye likes to travel.
const _MEASURE := 980.0
const _KEY_STEP := 90.0
const _RULE_AT := 6.0

## How much has been read aloud, from 0 to 1.
var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()
var is_read_aloud := false:
	set(value):
		is_read_aloud = value
		queue_redraw()

var _scroll := ScrollContainer.new()
var _column := VBoxContainer.new()
var _title := MenuScreen.paragraph("", &"Heading")
var _text := MenuScreen.paragraph("", &"Reading")
var _source := MenuScreen.paragraph("", &"Quiet")


func _init() -> void:
	focus_mode = FOCUS_ALL
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	# It can hold the focus, so it must show it; there is nowhere further right to go.
	focus_neighbor_right = ^"."
	focus_neighbor_top = ^"."
	focus_neighbor_bottom = ^"."


func _ready() -> void:
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_scroll.offset_top = 26.0
	_scroll.offset_left = MenuItem.INDENT
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_column.size_flags_horizontal = SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 26)
	_scroll.add_child(_column)
	for label: Label in [_title, _text, _source]:
		_column.add_child(label)
	resized.connect(_fit)
	_fit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_down", true) or event.is_action_pressed(&"ui_page_down", true):
		accept_event()
		scroll_by(_KEY_STEP)
	elif event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_page_up", true):
		accept_event()
		scroll_by(-_KEY_STEP)


func _fit() -> void:
	_scroll.offset_right = minf(MenuItem.INDENT + _MEASURE - size.x, 0.0)


func show_record(record: Dictionary, is_found: bool) -> void:
	_title.text = record["title"] if is_found else tr(&"record.locked")
	_text.text = record["text"] if is_found else ""
	_source.text = ""
	if is_found:
		_source.text = tr(&"record.source").format({"chapter": record["source"]})
	_scroll.scroll_vertical = 0
	progress = 0.0


func scroll_by(pixels: float) -> void:
	_scroll.scroll_vertical += roundi(pixels)


func ember_point() -> Vector2:
	return global_position + Vector2(MenuItem.LINE_X, _RULE_AT)


## The rule above the page. While a voice reads, it fills.
func _draw() -> void:
	var from := Vector2(MenuItem.LINE_X, _RULE_AT)
	Look.engrave(self, from, Vector2(size.x, _RULE_AT), true)
	if has_focus():
		draw_line(from, Vector2(MenuItem.INDENT + 120.0, _RULE_AT), Look.color(self, &"ember"), 3.0)
	if is_read_aloud:
		var to := Vector2(lerpf(MenuItem.LINE_X, size.x, progress), _RULE_AT)
		draw_line(from, to, Look.color(self, &"text"), 4.0)
