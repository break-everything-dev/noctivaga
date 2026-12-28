class_name ConfirmBand
extends MenuScreen
## Asks one question before something that cannot be undone, on a band across the whole screen.
## The safe answer is chosen first.

var _title := ""
var _text := ""
var _glyphs: Dictionary[String, Glyph] = {}
var _yes_id := &"menu.yes"
var _deed: Callable
var _no: MenuItem
var _band := MarginContainer.new()


## [param glyphs] may name keys that appear in [param text] in braces.
func _init(
	title: String,
	text: String,
	deed: Callable,
	yes_id: StringName = &"menu.yes",
	glyphs: Dictionary[String, Glyph] = {}
) -> void:
	super()
	is_overlay = true
	backdrop = Backdrop.NONE
	_title = title
	_text = text
	_deed = deed
	_yes_id = yes_id
	_glyphs = glyphs


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_build()


func _build() -> void:
	_band.set_anchors_and_offsets_preset(PRESET_HCENTER_WIDE)
	_band.grow_vertical = GROW_DIRECTION_BOTH
	for side: String in ["margin_top", "margin_bottom"]:
		_band.add_theme_constant_override(side, 44)
	for side: String in ["margin_left", "margin_right"]:
		_band.add_theme_constant_override(side, 80)
	add_child(_band)
	_band.draw.connect(_draw_band)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 900.0
	list.size_flags_horizontal = SIZE_SHRINK_CENTER
	list.add_theme_constant_override("separation", 14)
	_band.add_child(list)
	var heading := paragraph(_title, &"Heading")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(heading)
	var text := PromptText.new()
	text.glyphs = _glyphs
	text.text = _text
	text.color_id = &"text"
	list.add_child(text)
	var gap := Control.new()
	gap.custom_minimum_size.y = 18.0
	list.add_child(gap)
	var answers := HBoxContainer.new()
	answers.alignment = BoxContainer.ALIGNMENT_CENTER
	answers.add_theme_constant_override("separation", 90)
	list.add_child(answers)
	_no = _answer(&"menu.no", go_back)
	var yes := _answer(_yes_id, _agree)
	answers.add_child(_no)
	answers.add_child(yes)
	for pair: Array in [[_no, yes], [yes, _no]]:
		var from := pair[0] as MenuItem
		var to := pair[1] as MenuItem
		for side: Side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			from.set_focus_neighbor(side, from.get_path_to(to))


func first_focus() -> Control:
	return _no


func _agree() -> void:
	closed.emit()
	_deed.call()


func _answer(text_id: StringName, deed: Callable) -> MenuItem:
	var item := MenuItem.new(text_id, deed)
	item.stance = MenuItem.Stance.BENEATH
	return item


func _draw_band() -> void:
	var box := Rect2(Vector2.ZERO, _band.size)
	_band.draw_rect(box, Look.color(_band, &"ground_deep"))
	for y: float in [0.0, box.size.y]:
		Look.engrave(_band, Vector2(0.0, y), Vector2(box.size.x, y), true)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
