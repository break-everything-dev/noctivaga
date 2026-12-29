class_name ChaptersScreen
extends MenuScreen
## The journey laid out as a road. The ember walks to the mark of a chapter, and beneath the road
## stands what that chapter is called.

const _TITLE_SIZE := 84

var _road := RoadLine.new()
var _marks: Array[RoadMark] = []
var _number := _centred(&"Quiet")
var _title := _centred(&"Heading")
var _epigraph := _centred(&"Reading")
var _source := _centred(&"Quiet")
var _chosen := &""


func _build() -> void:
	add_heading(tr(&"menu.chapters"))
	column.add_child(_filler(0.7))
	_road.custom_minimum_size.y = 120.0
	_road.has_ember = false
	_road.reached = -1
	column.add_child(_road)
	var ids := Game.chapter_ids()
	for index in ids.size():
		var is_open := SaveGame.has_chapter(ids[index])
		var mark := RoadMark.new(_text_of(ids[index], "title") if is_open else tr(&"menu.locked"))
		mark.is_open = is_open
		mark.focus_entered.connect(_show_chapter.bind(ids[index]))
		mark.pressed.connect(_walk.bind(ids[index]))
		_marks.append(mark)
		_road.add_child(mark)
		if is_open:
			_road.reached = index
	for index in _marks.size():
		var next := _marks[(index + 1) % _marks.size()]
		for side: Side in [SIDE_RIGHT, SIDE_BOTTOM]:
			_marks[index].set_focus_neighbor(side, _marks[index].get_path_to(next))
		for side: Side in [SIDE_LEFT, SIDE_TOP]:
			next.set_focus_neighbor(side, next.get_path_to(_marks[index]))
	_road.resized.connect(_place_marks)
	_place_marks()
	for label: Label in [_number, _title, _epigraph, _source]:
		column.add_child(label)
	column.add_child(_filler(1.0))
	add_hint(&"ui_accept", &"menu.play", func() -> void: _walk(_chosen))
	add_hint(&"ui_cancel", &"menu.back", go_back)


## Where the journey stands, or the first mark that can be walked.
func first_focus() -> Control:
	var current := Game.chapter_ids().find(StringName(SaveGame.read()["chapter"] as String))
	if current >= 0:
		return _marks[current]
	return _marks[maxi(_road.reached, 0)]


func _show_chapter(id: StringName) -> void:
	_chosen = id
	var is_open := SaveGame.has_chapter(id)
	_number.text = _text_of(id, "number")
	_title.text = _text_of(id, "title") if is_open else tr(&"menu.locked")
	_epigraph.text = _text_of(id, "epigraph") if is_open else ""
	_fit_title()
	_source.text = ""
	if is_open:
		_source.text = tr(&"record.source").format({"chapter": _text_of(id, "epigraph_source")})


func _walk(id: StringName) -> void:
	if not SaveGame.has_chapter(id):
		Audio.sfx(&"ui_refuse")
		return
	Audio.sfx(&"ui_accept")
	if SaveGame.has_progress():
		var question := ConfirmBand.new(
			tr(&"confirm.walk_title"),
			tr(&"confirm.walk_text"),
			Game.goto_chapter.bind(id),
			&"menu.begin"
		)
		screen_requested.emit(question)
	else:
		Game.goto_chapter(id)


func _place_marks() -> void:
	_fit_title()
	var wide := _road.size.x / _marks.size()
	for index in _marks.size():
		_marks[index].size = Vector2(wide, _road.size.y)
		_marks[index].position = Vector2(_road.mark_at(index).x - wide / 2.0, 0.0)


## The name of a chapter stays on one line.
func _fit_title() -> void:
	var fitted := Look.fitting_size(Look.DISPLAY, _title.text, _TITLE_SIZE, _road.size.x)
	_title.add_theme_font_size_override("font_size", fitted)


static func _text_of(id: StringName, part: String) -> String:
	return TextCatalogue.find(StringName("chapter.%s.%s" % [id, part]))


static func _centred(variation: StringName) -> Label:
	var label := paragraph("", variation)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


static func _filler(share: float) -> Control:
	var filler := Control.new()
	filler.size_flags_vertical = SIZE_EXPAND_FILL
	filler.size_flags_stretch_ratio = share
	return filler
