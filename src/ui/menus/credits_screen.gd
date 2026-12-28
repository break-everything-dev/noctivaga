class_name CreditsScreen
extends MenuScreen
## Everyone and everything that made this, rising through the dark. The list of materials is read
## from CREDITS.md, so nothing can be used and not be named.

const _FILE := "res://CREDITS.md"
const _MUSIC := &"credits"
const _SPEED := 62.0
const _FAST := 9.0
## The last words stay this long.
const _FAREWELL := 7.0
const _WIDEST := 1100.0
const _OPENING: Array[StringName] = [
	&"credits.adapted",
	&"credits.hodgson",
	&"credits.words",
	&"credits.voices",
	&"credits.made",
	&"credits.engine",
	&"credits.materials"
]

var _roll := VBoxContainer.new()
var _at := 0.0
var _left := _FAREWELL
var _end: Label
var _hint: HintButton


func _init() -> void:
	super()
	backdrop = Backdrop.NONE
	theme = Look.night()


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	Audio.music(_MUSIC, 3.0)
	_roll.alignment = BoxContainer.ALIGNMENT_BEGIN
	_roll.add_theme_constant_override("separation", 30)
	_roll.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_roll)
	_add_name()
	for id in _OPENING:
		_add(tr(id), &"Reading")
	_gap(80.0)
	_add_file()
	_gap(120.0)
	_add(tr(&"credits.text_thanks"), &"Reading")
	_gap(size.y * 0.5)
	_end = _add(tr(&"credits.end"), &"Heading")
	_end.draw.connect(func() -> void: Ember.paint(_end, Vector2(_end.size.x / 2.0, -48.0), 7.0))
	_hint = HintButton.new(&"ui_cancel", &"menu.back", go_back)
	add_child(_hint)
	resized.connect(_fit)
	_fit()
	_at = size.y * 0.42


func _process(delta: float) -> void:
	var push := Input.get_axis(&"ui_up", &"ui_down")
	if Input.is_action_pressed(&"ui_accept"):
		push = 1.0
	var is_over := _roll.position.y + _end.position.y <= size.y * 0.46
	if is_over and push >= 0.0:
		_left -= delta
		if _left <= 0.0:
			go_back()
		return
	_at -= _SPEED * delta * (1.0 + push * _FAST)
	_at = minf(_at, size.y * 0.42)
	_roll.position.y = _at


func _exit_tree() -> void:
	if Game.chapter == null:
		Audio.music(&"title", 3.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)


## The name with the light above its middle letter.
func _add_name() -> void:
	var mark := Wordmark.new()
	mark.tint = Look.color(self, &"text")
	mark.custom_minimum_size.y = 190.0
	mark.draw.connect(func() -> void: Ember.paint(mark, Vector2(mark.size.x / 2.0, -36.0), 7.0))
	_roll.add_child(mark)
	_add(tr(&"game.subtitle"), &"Name")
	_gap(70.0)


## A small part of Markdown is enough: headings, paragraphs, lists and links.
func _add_file() -> void:
	if not FileAccess.file_exists(_FILE):
		return
	for line in CreditsText.read(FileAccess.get_file_as_string(_FILE)):
		match line.kind:
			CreditsText.Kind.HEADING:
				_gap(40.0)
				_add(line.text, &"Name")
			CreditsText.Kind.TEXT:
				_add(line.text, &"")
			CreditsText.Kind.DETAIL:
				_add(line.text, &"Quiet")


func _add(text: String, variation: StringName) -> Label:
	var label := paragraph(text, variation)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roll.add_child(label)
	return label


func _gap(high: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = high
	_roll.add_child(gap)


func _fit() -> void:
	var wide := minf(size.x * 0.86, _WIDEST)
	_roll.size.x = wide
	_roll.position.x = (size.x - wide) / 2.0
	_hint.position = Vector2(size.x * 0.055, size.y - 70.0)
	_hint.size = _hint.get_combined_minimum_size()
