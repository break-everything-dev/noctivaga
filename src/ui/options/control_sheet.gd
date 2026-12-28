class_name ControlSheet
extends Control
## The controls at a glance, for the device in the player's hands.

const _ACTIONS: Array[StringName] = [
	&"move",
	&"look",
	&"sprint",
	&"crouch",
	&"dodge",
	&"interact",
	&"listen",
	&"call",
	&"spin",
	&"strike",
	&"throw",
	&"guide"
]
const _ROW := 58.0
const _GLYPH := 40.0


func _init() -> void:
	custom_minimum_size.y = _ROW * _ACTIONS.size()
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	Events.input_device_changed.connect(func(_is_pad: bool) -> void: queue_redraw())
	Settings.changed.connect(func(_key: StringName, _value: Variant) -> void: queue_redraw())


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _draw() -> void:
	var column := size.x * 0.42
	for row in _ACTIONS.size():
		var action := _ACTIONS[row]
		var middle := _ROW * (row + 0.5)
		var x := column
		var glyphs := Glyph.for_action(action, InputWatch.is_pad)
		glyphs.reverse()
		for glyph in glyphs:
			x -= glyph.width(_GLYPH)
			glyph.paint(
				self,
				Vector2(x, middle - _GLYPH / 2.0),
				_GLYPH,
				Look.color(self, &"text"),
				Look.color(self, &"ground_deep")
			)
			x -= 6.0
		var text := _name_of(action)
		var room := size.x - column - 28.0
		var font_size := Look.fitting_size(Look.TEXT, text, Look.BODY, room)
		draw_string(
			Look.TEXT,
			Vector2(column + 28.0, middle + font_size * 0.34),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			room,
			font_size,
			Look.color(self, &"text_quiet")
		)


func _name_of(action: StringName) -> String:
	if action in [&"move", &"look"]:
		return tr(StringName("controls.%s" % action))
	return BindingBook.label_of(action)
