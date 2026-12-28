class_name PauseScreen
extends MenuScreen
## The world stands still. Where he is, what he is trying to do, and the ways on.

const _WIDTH := 640.0

var _objective := ""
var _note := ""
var _list := RuledList.new()


## [param note] says why the game paused by itself, if it did.
func _init(objective: String, note := "") -> void:
	super()
	backdrop = Backdrop.GAME
	_objective = objective
	_note = note


func _build() -> void:
	# The plate stands at the left edge, so the words must not move in on a wide screen.
	frame.widest = INF
	column.size_flags_horizontal = SIZE_SHRINK_BEGIN
	column.custom_minimum_size.x = _WIDTH
	add_heading(tr(&"menu.paused"))
	var id := Game.chapter.chapter_id if Game.chapter != null else &""
	var chapter_name := TextCatalogue.find(StringName("chapter.%s.title" % id))
	if not chapter_name.is_empty():
		column.add_child(paragraph(chapter_name, &"Name"))
	if not _objective.is_empty():
		column.add_child(paragraph(_objective))
	if not _note.is_empty():
		column.add_child(paragraph(_note, &"Strong"))
	var gap := Control.new()
	gap.custom_minimum_size.y = 6.0
	column.add_child(gap)
	add_scroll(_list)
	_list.add_item(&"menu.resume", go_back)
	_list.add_item(&"menu.records", func() -> void: screen_requested.emit(RecordsScreen.new()))
	_list.add_item(&"menu.options", func() -> void: screen_requested.emit(OptionsScreen.new()))
	_list.add_item(&"menu.retry", _ask_retry)
	_list.add_item(&"menu.pass", _ask_pass)
	_list.add_item(&"menu.to_title", _ask_title)
	_list.add_item(&"menu.quit", _ask_quit)
	_list.close_ring()
	add_hint(&"ui_accept", &"menu.accept", _press_chosen)
	add_hint(&"ui_cancel", &"menu.resume", go_back)


func first_focus() -> Control:
	return _list.get_child(0) as Control


func _ask_retry() -> void:
	_ask(&"confirm.retry_title", &"confirm.to_title_text", _retry)


func _ask_pass() -> void:
	_ask(&"confirm.pass_title", &"confirm.pass_text", Game.skip_encounter)


func _ask_title() -> void:
	_ask(&"confirm.to_title_title", &"confirm.to_title_text", Game.show_title)


func _ask_quit() -> void:
	_ask(&"confirm.quit_title", &"confirm.quit_text", Game.quit)


func _ask(title_id: StringName, text_id: StringName, deed: Callable) -> void:
	screen_requested.emit(ConfirmBand.new(tr(title_id), tr(text_id), deed))


func _retry() -> void:
	var id := Game.chapter.chapter_id
	var progress := SaveGame.read()
	var is_saved_here: bool = progress["chapter"] == String(id)
	var checkpoint := StringName(progress["checkpoint"] as String) if is_saved_here else &""
	Game.goto_chapter(id, checkpoint)
