class_name OptionRow
extends Control
## One setting in a list: its name at the left, its value at the right. Left and right change it,
## accept presses it, and with the mouse every part can be clicked or dragged.
##
## Subclasses draw the value and say what changing it means. The row reads and writes [Settings]
## itself, so a change from anywhere else shows at once.

const HEIGHT := 62.0
## With a name that needs two lines.
const TALL := 80.0

## Share of the row that the value takes.
const VALUE_SHARE := 0.45
const _GROW := 0.18
## Seconds until a held direction repeats, and between repeats.
const _FIRST_REPEAT := 0.38
const _NEXT_REPEAT := 0.075

var key := &""
var value_share := VALUE_SHARE
var spec: Dictionary = {}

var _drawn := 0.0
var _held := 0
var _repeat_in := 0.0


static func create(option: Dictionary) -> OptionRow:
	var row: OptionRow
	match option["type"]:
		"bool":
			row = ToggleRow.new()
		"enum":
			row = ChoiceRow.new()
		"binding":
			row = BindingRow.new()
		_:
			row = ScaleRow.new()
	row.spec = option
	row.key = option["key"]
	return row


func _init() -> void:
	focus_mode = FOCUS_ALL
	custom_minimum_size = Vector2(0.0, HEIGHT)
	size_flags_horizontal = SIZE_EXPAND_FILL


func _ready() -> void:
	mouse_entered.connect(_on_pointed)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(_make_room)
	Settings.changed.connect(_on_setting_changed)
	accessibility_description = spec["text"]
	_describe()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _process(delta: float) -> void:
	var target := 1.0 if has_focus() else 0.0
	if _drawn != target:
		_drawn = move_toward(_drawn, target, delta / _GROW)
		queue_redraw()
	if has_focus():
		_repeat_held(delta)


func _gui_input(event: InputEvent) -> void:
	if event.is_action(&"ui_left") or event.is_action(&"ui_right"):
		# Read in _process, so that sticks and keys repeat alike. The focus must not move.
		accept_event()
	elif event.is_action_pressed(&"ui_accept"):
		accept_event()
		press()
	elif event.is_action_pressed(&"menu_extra"):
		accept_event()
		restore()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				grab_focus()
			_click(button.position, button.pressed)
	elif event is InputEventMouseMotion:
		if (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
			_drag((event as InputEventMouseMotion).position)


func value() -> Variant:
	return Settings.get_value(key)


## The value in words.
func value_text() -> String:
	return str(value())


## Changes the value by one step to the left (-1) or right (+1).
func adjust(_direction: int) -> void:
	pass


func press() -> void:
	adjust(1)


## Back to the default, this one only.
func restore() -> void:
	set_to(spec["default"])


func set_to(new_value: Variant) -> void:
	if Settings.get_value(key) != new_value:
		Settings.set_value(key, new_value)
		Audio.sfx(&"ui_adjust")


func ember_point() -> Vector2:
	return global_position + Vector2(MenuItem.LINE_X, size.y / 2.0)


## The part of the row that holds the value.
func value_box() -> Rect2:
	var wide := size.x * value_share
	return Rect2(size.x - wide, 0.0, wide, size.y)


func _draw() -> void:
	_draw_label()
	_draw_value(value_box())
	if _drawn > 0.0:
		var from := Vector2(MenuItem.LINE_X + 14.0, size.y / 2.0)
		var share := 1.0 - pow(1.0 - _drawn, 3.0)
		var ember := Look.color(self, &"ember")
		draw_line(
			from,
			from + Vector2((MenuItem.INDENT - MenuItem.LINE_X - 26.0) * share, 0.0),
			ember,
			2.0
		)
		draw_line(
			Vector2(MenuItem.INDENT, size.y - 3.0),
			Vector2(lerpf(MenuItem.INDENT, size.x, share), size.y - 3.0),
			Color(ember, 0.8),
			1.5
		)


func _label_room() -> float:
	return value_box().position.x - MenuItem.INDENT - 24.0


## Whether the name needs two lines. Judged by the wider letters of the chosen row, so that a row
## never changes its height when it is chosen.
func _is_tall() -> bool:
	var wide := Look.TEXT_STRONG.get_string_size(
		spec["label"] as String, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL
	)
	return wide.x > _label_room()


func _make_room() -> void:
	custom_minimum_size.y = TALL if _is_tall() else HEIGHT


func _draw_label() -> void:
	var text := spec["label"] as String
	var room := _label_room()
	var font := Look.TEXT_STRONG if has_focus() else Look.TEXT
	var font_size := Look.fitting_size(font, text, Look.BODY, room)
	var ink := Look.color(self, &"text" if has_focus() else &"text_quiet")
	var base := size.y / 2.0 + font_size * 0.34
	if not _is_tall():
		draw_string(
			font,
			Vector2(MenuItem.INDENT, base),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			ink
		)
		return
	# Two lines at the smallest size, for languages that need the room.
	base = size.y / 2.0 - 7.0
	draw_multiline_string(
		font,
		Vector2(MenuItem.INDENT, base),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		room,
		font_size,
		2,
		ink
	)


func _draw_value(_box: Rect2) -> void:
	pass


## Text in the value box, centred on [param middle].
func _write(text: String, middle: Vector2, room: float, ink: Color, font: Font = Look.TEXT) -> void:
	var font_size := Look.fitting_size(font, text, Look.BODY, room)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := middle + Vector2(-minf(wide, room) / 2.0, font_size * 0.34)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, room, font_size, ink)


func _click(_at: Vector2, _is_down: bool) -> void:
	pass


func _drag(_at: Vector2) -> void:
	pass


func _repeat_held(delta: float) -> void:
	var direction := (
		int(Input.is_action_pressed(&"ui_right")) - int(Input.is_action_pressed(&"ui_left"))
	)
	if direction != _held:
		_held = direction
		_repeat_in = _FIRST_REPEAT
		if direction != 0:
			adjust(direction)
		return
	if direction == 0:
		return
	_repeat_in -= delta
	if _repeat_in <= 0.0:
		_repeat_in += _NEXT_REPEAT
		adjust(direction)


func _describe() -> void:
	accessibility_name = "%s: %s" % [spec["label"], value_text()]
	queue_redraw()


func _on_setting_changed(changed_key: StringName, _value: Variant) -> void:
	if changed_key == key:
		_describe()


func _on_pointed() -> void:
	if InputWatch.is_pointing:
		grab_focus()
