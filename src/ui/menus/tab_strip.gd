class_name TabStrip
extends Control
## The pages of a screen side by side. Shoulder buttons turn them from anywhere; the strip can also
## be reached like any other entry, and each name can be clicked.

signal turned(index: int)

const _HEIGHT := 62.0
const _SIZE := 36
const _GAP := 46.0
const _LEAST_GAP := 14.0
const _GLYPH := 34.0

var names := PackedStringArray()
var current := 0

var _boxes: Array[Rect2] = []
var _font_size := _SIZE


func _init(tab_names: PackedStringArray) -> void:
	names = tab_names
	focus_mode = FOCUS_ALL
	custom_minimum_size.y = _HEIGHT
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND


func _ready() -> void:
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(_measure)
	Events.input_device_changed.connect(func(_is_pad: bool) -> void: _measure())
	_measure()
	_describe()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_left"):
		accept_event()
		turn(-1)
	elif event.is_action_pressed(&"ui_right"):
		accept_event()
		turn(1)
	elif event is InputEventMouseButton and event.is_pressed():
		for index in _boxes.size():
			if _boxes[index].has_point((event as InputEventMouseButton).position):
				show_page(index)


func turn(direction: int) -> void:
	show_page(posmod(current + direction, names.size()))


func show_page(index: int) -> void:
	if index == current:
		return
	current = index
	_describe()
	Audio.sfx(&"ui_move")
	turned.emit(index)


func ember_point() -> Vector2:
	var box := _boxes[current]
	return global_position + Vector2(box.get_center().x, _HEIGHT - 6.0)


func _draw() -> void:
	Look.engrave(self, Vector2(0.0, _HEIGHT - 6.0), Vector2(size.x, _HEIGHT - 6.0), true)
	for index in names.size():
		var box := _boxes[index]
		var is_current := index == current
		var ink := Look.color(self, &"text" if is_current else &"text_quiet")
		var base := _HEIGHT / 2.0 + _font_size * 0.2
		draw_string(
			Look.DISPLAY,
			Vector2(box.position.x, base),
			names[index],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			_font_size,
			ink
		)
		if is_current:
			var y := _HEIGHT - 6.0
			var line := Look.color(self, &"ember" if has_focus() else &"text")
			draw_line(Vector2(box.position.x, y), Vector2(box.end.x, y), line, 5.0)
	_draw_glyph(&"menu_previous", 0.0)
	var glyphs := Glyph.for_action(&"menu_next", InputWatch.is_pad)
	if not glyphs.is_empty():
		_draw_glyph(&"menu_next", _boxes[-1].end.x + _room())


func _draw_glyph(action: StringName, x: float) -> void:
	for glyph in Glyph.for_action(action, InputWatch.is_pad):
		glyph.paint(
			self,
			Vector2(x, (_HEIGHT - 12.0 - _GLYPH) / 2.0),
			_GLYPH,
			Look.color(self, &"text_quiet"),
			Look.color(self, &"ground_deep")
		)


## Room for one glyph and the space after it.
func _room() -> float:
	return 22.0


func _measure() -> void:
	var side := 0.0
	for action: StringName in [&"menu_previous", &"menu_next"]:
		for glyph in Glyph.for_action(action, InputWatch.is_pad):
			side = maxf(side, glyph.width(_GLYPH) + _room())
	var room := size.x - side * 2.0
	var gap := _GAP
	_font_size = _SIZE
	# First the letters get smaller, then the gaps.
	while _font_size > Look.SMALL and _length(gap) > room:
		_font_size -= 1
	if _length(gap) > room and names.size() > 1:
		gap = maxf(gap - (_length(gap) - room) / (names.size() - 1), _LEAST_GAP)
	_boxes.clear()
	var x := side
	for tab in names:
		var wide := _wide(tab)
		_boxes.append(Rect2(x, 0.0, wide, _HEIGHT))
		x += wide + gap
	queue_redraw()


func _length(gap: float) -> float:
	var sum := gap * (names.size() - 1)
	for tab in names:
		sum += _wide(tab)
	return sum


func _wide(text: String) -> float:
	return Look.DISPLAY.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size).x


func _describe() -> void:
	accessibility_name = names[current]
	queue_redraw()
