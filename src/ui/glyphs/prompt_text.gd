class_name PromptText
extends Control
## Text with keys and buttons set into it: [code]"Hold {listen} to hush the world"[/code].
##
## Names in braces are actions; they are drawn as the button that is bound to them on the device in
## use, and change at once when the player rebinds or picks up something else. Other names can be
## supplied through [member glyphs].

## Already translated text.
@export_multiline var text := "":
	set(value):
		if value != text:
			text = value
			_rebuild()
@export var font_size := Look.BODY:
	set(value):
		if value != font_size:
			font_size = value
			_rebuild()
@export var color_id: StringName = &"text"
@export var alignment := HORIZONTAL_ALIGNMENT_CENTER
## Lines never get longer than this, whatever room there is.
@export var longest_line := 900.0

## Supplied glyphs by name, for buttons that are not (yet) bound to an action.
var glyphs: Dictionary[String, Glyph] = {}

var _words: Array[Array] = []
var _widths := PackedFloat32Array()
var _lines: Array[Vector2i] = []
var _tokens := RegEx.create_from_string("\\{(\\w+)\\}")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Events.input_device_changed.connect(func(_is_pad: bool) -> void: _rebuild())
	Settings.changed.connect(_on_setting_changed)
	resized.connect(_set_lines)
	_rebuild()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _get_minimum_size() -> Vector2:
	return Vector2(0.0, maxf(_lines.size(), 1) * _line_height())


## Width of the longest line as set now.
func text_width() -> float:
	return LineBreaker.widest(_widths, _space(), _lines)


## Actions named in the text, in order.
static func actions_in(prompt: String) -> Array[StringName]:
	var found: Array[StringName] = []
	for hit in RegEx.create_from_string("\\{(\\w+)\\}").search_all(prompt):
		found.append(StringName(hit.get_string(1)))
	return found


## The whole text in words, for screen readers.
func spoken() -> String:
	var parts := PackedStringArray()
	for word in _words:
		var part := ""
		for piece: Variant in word:
			part += (piece as Glyph).spoken() if piece is Glyph else piece as String
		parts.append(part)
	return " ".join(parts)


func _draw() -> void:
	var ink := Look.color(self, color_id)
	var space := _space()
	for row in _lines.size():
		var line := _lines[row]
		var x := _line_start(LineBreaker.length(_widths, space, line))
		var base := row * _line_height() + _line_height() * 0.5 + font_size * 0.34
		for index in range(line.x, line.y):
			_draw_word(_words[index], Vector2(x, base), ink)
			x += _widths[index] + space


func _draw_word(word: Array, at: Vector2, ink: Color) -> void:
	for piece: Variant in word:
		if piece is Glyph:
			var glyph := piece as Glyph
			var top := at.y - font_size * 0.34 - _glyph_height() / 2.0
			glyph.paint(self, Vector2(at.x, top), _glyph_height(), ink, _glyph_back())
		else:
			draw_string(
				Look.TEXT, at, piece as String, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink
			)
		at.x += _piece_width(piece)


func _rebuild() -> void:
	if not is_node_ready():
		return
	_words.clear()
	_widths.clear()
	for part in text.replace("\n", " ").split(" ", false):
		_add_word(part)
	accessibility_name = spoken()
	_set_lines()


func _add_word(part: String) -> void:
	var word: Array = []
	var from := 0
	for hit in _tokens.search_all(part):
		if hit.get_start() > from:
			word.append(part.substr(from, hit.get_start() - from))
		word.append_array(_glyphs_for(hit.get_string(1)))
		from = hit.get_end()
	if from < part.length():
		word.append(part.substr(from))
	var wide := 0.0
	for piece: Variant in word:
		wide += _piece_width(piece)
	_words.append(word)
	_widths.append(wide)


func _glyphs_for(token: String) -> Array:
	if glyphs.has(token):
		return [glyphs[token]]
	var action := StringName(token)
	if token in ["accept", "cancel"]:
		action = StringName("ui_" + token)
	var found: Array = Glyph.for_action(action, InputWatch.is_pad)
	return found if not found.is_empty() else [tr(&"binding.none")]


func _set_lines() -> void:
	var limit := longest_line
	if size.x > 1.0:
		limit = minf(limit, size.x)
	_lines = LineBreaker.balance(_widths, _space(), limit)
	update_minimum_size()
	queue_redraw()


func _line_start(line_width: float) -> float:
	match alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			return (size.x - line_width) / 2.0
		HORIZONTAL_ALIGNMENT_RIGHT:
			return size.x - line_width
	return 0.0


func _piece_width(piece: Variant) -> float:
	if piece is Glyph:
		return (piece as Glyph).width(_glyph_height()) + font_size * 0.12
	return Look.TEXT.get_string_size(piece as String, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## Behind each glyph: darkness over the game and on metal, the page itself on Vellum.
func _glyph_back() -> Color:
	return Color(0.0, 0.0, 0.0, 0.55) if Look.glow(self) > 0.5 else Look.color(self, &"ground")


func _glyph_height() -> float:
	return font_size * 1.42


func _line_height() -> float:
	return font_size * 1.62


func _space() -> float:
	return font_size * 0.3


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if String(key).begins_with(Settings.BINDING_PREFIX):
		_rebuild()
