class_name ChapterCard
extends FadingControl
## Opens a chapter on the dark: its number and name, a line from the novel, and the ember walking
## one mark further along the road.

signal finished

const _LENGTH := 6.4
const _TITLE_AT := 0.35
const _WALK_AT := 0.6
const _WALK_TIME := 2.2
const _EPIGRAPH_AT := 1.7
const _APPEAR := 0.9
## The card cannot be dismissed by the press that started it.
const _DEAF := 0.5

var _id := &""
var _age := 0.0
var _index := 0
var _is_running := false
var _road := RoadLine.new()


func _ready() -> void:
	super()
	fade_time = 0.7
	_road.anchor_left = 0.14
	_road.anchor_right = 0.86
	_road.anchor_top = 0.53
	_road.anchor_bottom = 0.53
	_road.offset_top = -30.0
	_road.offset_bottom = 30.0
	add_child(_road)


func _process(delta: float) -> void:
	super(delta)
	if not visible:
		return
	_age += delta
	var walked := smoothstep(0.0, 1.0, (_age - _WALK_AT) / _WALK_TIME)
	_road.place = lerpf(maxf(_index - 1.0, 0.0), _index, walked)
	_road.reached = _index if walked >= 1.0 else _index - 1
	queue_redraw()
	if _is_running and _age >= _LENGTH:
		_end()


func _input(event: InputEvent) -> void:
	if not _is_running or _age < _DEAF or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		_end()


func begin(id: StringName) -> void:
	_id = id
	_index = Game.chapter_ids().find(id)
	_age = 0.0
	_is_running = true
	accessibility_name = "%s. %s. %s" % [_text("number"), _text("title"), _text("epigraph")]
	appear()


func _draw() -> void:
	var road_y := size.y * 0.53
	var title_size := Look.fitting_size(Look.DISPLAY, _text("title"), Look.GREAT, size.x * 0.84)
	var shown := clampf((_age - _TITLE_AT) / _APPEAR, 0.0, 1.0)
	_line(Look.DISPLAY, _text("title"), title_size, road_y - 84.0, &"text", shown)
	_line(Look.TEXT, _text("number"), Look.BODY, road_y - 98.0 - title_size, &"text_quiet", shown)
	shown = clampf((_age - _EPIGRAPH_AT) / _APPEAR, 0.0, 1.0)
	var base := road_y + 104.0
	var words := _text("epigraph").split(" ", false)
	var widths := PackedFloat32Array()
	for word in words:
		widths.append(_wide(Look.DISPLAY, word, Look.READING))
	var space := _wide(Look.DISPLAY, " ", Look.READING)
	for line in LineBreaker.balance(widths, space, minf(size.x * 0.8, 1000.0)):
		_line(
			Look.DISPLAY, " ".join(words.slice(line.x, line.y)), Look.READING, base, &"text", shown
		)
		base += Look.READING * 1.42
	var source := tr(&"record.source").format({"chapter": _text("epigraph_source")})
	_line(Look.TEXT, source, Look.SMALL, base + 14.0, &"text_quiet", shown)


func _end() -> void:
	_is_running = false
	finished.emit()


func _text(part: String) -> String:
	return TextCatalogue.find(StringName("chapter.%s.%s" % [_id, part]))


func _line(
	font: Font, text: String, font_size: int, base: float, color_id: StringName, shown: float
) -> void:
	var ink := Look.color(self, color_id)
	ink.a *= smoothstep(0.0, 1.0, shown)
	var x := (size.x - _wide(font, text, font_size)) / 2.0
	draw_string(font, Vector2(x, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


func _wide(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
