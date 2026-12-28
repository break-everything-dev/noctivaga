class_name Subtitles
extends Control
## Shows what is being said: who, in which manner, never more than two lines, in time with the
## voice.
##
## The manner of a line is shown by its lettering, not by colour alone: thoughts lean, the aether
## has rings beside the name, Records are set like a book, and a hail from the Pyramid is large and
## wide.

const _FONT_SIZE := 33
const _NAME_SHARE := 0.8
const _LEADING := 1.32
const _FADE := 0.12
const _WIDTH_SHARE := 0.74
const _LONGEST := 46.0  # times the font size
const _STYLES: Dictionary[String, Font] = {
	"spoken": Look.TEXT,
	"thought": Look.TEXT_SLANTED,
	"aether": Look.TEXT_SLANTED,
	"record": Look.DISPLAY,
	"hail": Look.TEXT_STRONG,
}

## A sample shows what it is given and does not listen to the story.
var is_sample := false

var _line: Dictionary = {}
var _pages: Array[PackedStringArray] = []
var _timings := PackedFloat32Array()
var _page := 0
var _age := 0.0
var _strength := 0.0
var _is_wanted := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if not is_sample:
		accessibility_live = AccessibilityServer.LIVE_POLITE
		Events.speech_started.connect(show_line)
		Events.speech_finished.connect(_on_speech_finished)
	Settings.changed.connect(_on_setting_changed)
	resized.connect(_set_pages)


func _process(delta: float) -> void:
	_strength = move_toward(_strength, 1.0 if _is_wanted else 0.0, delta / _FADE)
	visible = _strength > 0.0
	if not visible:
		return
	_age += delta
	while _page + 1 < _timings.size() and _age > _timings[_page]:
		_age -= _timings[_page]
		_page += 1
	queue_redraw()


## Shows a line as [signal Events.speech_started] describes it.
func show_line(line: Dictionary) -> void:
	# A line without any sound must be read, whatever the setting says.
	if not (Settings.get_value(&"interface.subtitles") or line.get("silent", false)):
		return
	_line = line
	_is_wanted = true
	_page = 0
	_age = 0.0
	_set_pages()


func clear() -> void:
	_is_wanted = false


## The height that two lines and a name can take up.
static func most_room() -> float:
	var size_now := _FONT_SIZE * (Settings.get_value(&"interface.subtitle_size") as float)
	var name_room := _NAME_SHARE * 1.45 if Settings.get_value(&"interface.speaker_names") else 0.0
	return size_now * (_LEADING * SubtitlePager.LINES + name_room)


## The lines on screen at this moment, for tests.
func shown() -> PackedStringArray:
	return _pages[_page] if _is_wanted and _page < _pages.size() else PackedStringArray()


func _draw() -> void:
	if _page >= _pages.size():
		return
	var lines := _pages[_page]
	var font := _font()
	var font_size := _font_size()
	var leading := font_size * _LEADING
	var speaker := _speaker()
	var name_size := roundi(font_size * _NAME_SHARE)
	var name_room := name_size * 1.45 if not speaker.is_empty() else 0.0
	var top := size.y - leading * lines.size() - name_room
	var widest := _width(Look.DISPLAY, speaker, name_size) + name_size * 2.5
	for line in lines:
		widest = maxf(widest, _width(font, line, font_size))
	_draw_plate(Rect2((size.x - widest) / 2.0, top, widest, size.y - top))
	if not speaker.is_empty():
		_draw_name(speaker, name_size, top + name_size * 1.05)
	for row in lines.size():
		var x := (size.x - _width(font, lines[row], font_size)) / 2.0
		var base := top + name_room + leading * row + font_size * 0.98
		_write(font, Vector2(x, base), lines[row], font_size, &"text")


func _draw_plate(box: Rect2) -> void:
	var dark := _strength * (Settings.get_value(&"interface.subtitle_background") as float)
	var half := box.size / 2.0 + Vector2(110.0, 8.0)
	Look.draw_soft_plate(self, box.get_center() + Vector2(0, 2), half, dark, 1.0 - 100.0 / half.x)


func _draw_name(speaker: String, name_size: int, base: float) -> void:
	var wide := _width(Look.DISPLAY, speaker, name_size)
	var x := (size.x - wide) / 2.0
	_write(Look.DISPLAY, Vector2(x, base), speaker, name_size, &"text_quiet")
	if _line.get("channel", "") != "aether":
		return
	# Two small rings, one heavy and one light: this comes through the aether.
	var tint := Look.color(self, &"aether")
	tint.a *= _strength
	for side: float in [-1.0, 1.0]:
		var middle := Vector2(
			size.x / 2.0 + side * (wide / 2.0 + name_size), base - name_size * 0.3
		)
		draw_circle(middle, name_size * 0.17, tint, false, 2.6, true)
		draw_circle(middle, name_size * 0.36, tint, false, 1.2, true)


## Letters over a moving picture need an edge of their own, even without a plate.
func _write(font: Font, at: Vector2, text: String, font_size: int, color_id: StringName) -> void:
	var ink := Look.color(self, color_id)
	ink.a *= _strength
	var edge := Color(0, 0, 0, 0.85 * _strength)
	draw_string_outline(
		font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(font_size / 5, 4), edge
	)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


func _set_pages() -> void:
	if _line.is_empty():
		return
	var limit := minf(size.x * _WIDTH_SHARE, _font_size() * _LONGEST * 0.5)
	_pages = SubtitlePager.paginate(_line["text"] as String, _font(), _font_size(), limit)
	_timings = SubtitlePager.timings(_pages, _line.get("seconds", 1.0) as float)
	_page = clampi(_page, 0, maxi(_pages.size() - 1, 0))
	accessibility_name = "%s: %s" % [_speaker(), _line["text"]]
	queue_redraw()


func _font() -> Font:
	return _STYLES.get(_line.get("channel", "spoken"), Look.TEXT)


func _font_size() -> int:
	var scale_factor := Settings.get_value(&"interface.subtitle_size") as float
	if _line.get("channel", "") == "hail":
		scale_factor *= 1.15
	elif _line.get("channel", "") == "record":
		scale_factor *= 1.1
	return maxi(roundi(_FONT_SIZE * scale_factor), Look.SMALL)


func _speaker() -> String:
	if not Settings.get_value(&"interface.speaker_names"):
		return ""
	return TextCatalogue.find(StringName("speaker.%s" % _line.get("speaker", "")))


func _width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _on_speech_finished(id: StringName) -> void:
	if _line.get("id", &"") == id:
		clear()


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if String(key).begins_with("interface.sub") or key == &"interface.speaker_names":
		_set_pages()
