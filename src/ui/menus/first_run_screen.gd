class_name FirstRunScreen
extends MenuScreen
## The few questions before the first journey: brightness, sound and words, controls, and how to
## walk. Every page can be left as it is with one press.

const _PAGES := 4
const _LEFT_SHARE := 1.15

## The way to walk was chosen just now, so a new journey need not ask again.
static var has_chosen_way := false

var _deed: Callable
var _page := 0
var _body := HBoxContainer.new()
var _left := VBoxContainer.new()
var _right := VBoxContainer.new()
var _list: RuledList
var _steps := RoadLine.new()


## [param deed] is called when all questions are answered.
func _init(deed: Callable) -> void:
	super()
	_deed = deed
	engraving = 0.6


func _build() -> void:
	add_heading(tr(&"first_run.title"))
	_steps.marks = _PAGES
	_steps.has_ember = false
	_steps.custom_minimum_size = Vector2(320.0, 44.0)
	_steps.size_flags_horizontal = SIZE_SHRINK_BEGIN
	column.add_child(_steps)
	_body.add_theme_constant_override("separation", 80)
	add_scroll(_body)
	for side: VBoxContainer in [_left, _right]:
		side.size_flags_horizontal = SIZE_EXPAND_FILL
		side.add_theme_constant_override("separation", 26)
		_body.add_child(side)
	_left.size_flags_stretch_ratio = _LEFT_SHARE
	add_usual_hints()
	_show_page(0)


func first_focus() -> Control:
	if _page == 2:
		return _list.get_child(-1) as Control
	if _page == 3:
		return _list.get_child(DifficultyScreen.LEVELS.find(Game.difficulty)) as Control
	for child in _list.get_children():
		if (child as Control).focus_mode != FOCUS_NONE:
			return child as Control
	return null


## Back turns one page back; on the first page there is nothing to go back to.
func go_back() -> void:
	if _page > 0:
		_show_page(_page - 1)


func _show_page(page: int) -> void:
	_page = page
	_steps.reached = page
	_steps.queue_redraw()
	for side: VBoxContainer in [_left, _right]:
		for child in side.get_children():
			side.remove_child(child)
			child.queue_free()
	_list = RuledList.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	match page:
		0:
			_show_brightness()
		1:
			_show_words()
		2:
			_show_controls()
		3:
			_show_ways()
	if page < 3:
		_list.add_item(&"menu.next", _show_page.bind(page + 1))
	_left.add_child(_list)
	_list.close_ring()
	_last_focus = null
	first_focus().grab_focus.call_deferred()


func _show_brightness() -> void:
	_left.add_child(paragraph(tr(&"first_run.brightness")))
	_right.add_child(CalibrationFigure.new())
	_add_options([&"video.brightness"])


func _show_words() -> void:
	_left.add_child(paragraph(tr(&"first_run.sound"), &"Name"))
	_left.add_child(paragraph(tr(&"first_run.no_sound")))
	_right.add_child(SubtitleSample.new())
	_right.add_child(paragraph(tr(&"first_run.subtitles"), &"Quiet"))
	_add_options(
		[
			&"interface.subtitles",
			&"interface.speaker_names",
			&"interface.captions",
			&"interface.subtitle_size",
		]
	)


func _show_controls() -> void:
	_left.add_child(paragraph(tr(&"first_run.controls"), &"Name"))
	_right.add_child(ControlSheet.new())
	_list.add_item(
		&"first_run.change_controls",
		func() -> void: screen_requested.emit(OptionsScreen.new("bindings"))
	)


func _show_ways() -> void:
	_left.add_child(paragraph(tr(&"first_run.difficulty"), &"Name"))
	_right.add_child(paragraph(tr(&"first_run.done"), &"Quiet"))
	DifficultyScreen.fill(_list, _finish)


func _add_options(keys: Array[StringName]) -> void:
	for key in keys:
		for spec in Settings.describe():
			if spec["key"] == key:
				_list.add_child(OptionRow.create(spec))


func _finish(level: StringName) -> void:
	Game.difficulty = level
	Settings.set_value(&"interface.set_up", true)
	has_chosen_way = true
	_deed.call()
