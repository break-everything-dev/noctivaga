class_name RecordsScreen
extends MenuScreen
## The Records of the Redoubt: a shelf at the left, a page at the right, and a voice that reads.

const _LIST_WIDTH := 560.0
const _NARROW := 1300.0
const _NARROW_LIST_WIDTH := 400.0
## Pixels a second when the page is scrolled with a stick.
const _SCROLL_SPEED := 900.0

## Kept while the game runs, so the shelf opens where it was closed.
static var _last_read := &""

var _list := RuledList.new()
var _shelf := ScrollContainer.new()
var _page := RecordPage.new()
var _items: Dictionary[StringName, MenuItem] = {}
var _voice := AudioStreamPlayer.new()
var _chosen := &""
var _hear: HintButton


func _init() -> void:
	super()
	engraving = 0.4


func _build() -> void:
	_voice.bus = &"Voice"
	_voice.finished.connect(_stop)
	add_child(_voice)
	add_heading(tr(&"record.title"))
	var count := paragraph(
		tr(&"record.found").format(
			{"found": RecordShelf.count_found(), "total": RecordShelf.all().size()}
		),
		&"Quiet"
	)
	column.add_child(count)
	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 70)
	column.add_child(body)
	_shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shelf.follow_focus = true
	_shelf.add_child(_list)
	body.add_child(_shelf)
	body.add_child(_page)
	_fill_shelf()
	resized.connect(_fit)
	_fit()
	_hear = add_hint(&"ui_accept", &"record.play", _toggle_voice)
	add_hint(&"ui_cancel", &"menu.back", go_back)


func first_focus() -> Control:
	return _items.get(_last_read, _items.values()[0])


func go_back() -> void:
	_stop()
	super()


func _process(delta: float) -> void:
	if not is_active:
		return
	var scroll := Input.get_axis(&"look_up", &"look_down")
	if absf(scroll) > 0.2:
		_page.scroll_by(scroll * _SCROLL_SPEED * delta)
	if _voice.playing:
		_page.progress = _voice.get_playback_position() / _voice.stream.get_length()


func _fill_shelf() -> void:
	for category in RecordShelf.categories():
		var name_label := Label.new()
		name_label.text = "record.cat_%s" % category
		name_label.theme_type_variation = &"ShelfName"
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(name_label)
		for record in RecordShelf.all():
			if record["category"] == category:
				_add_record(record)
	var items := _items.values()
	(items[0] as MenuItem).focus_neighbor_top = (items[0] as MenuItem).get_path_to(
		items[-1] as Node
	)
	(items[-1] as MenuItem).focus_neighbor_bottom = (items[-1] as MenuItem).get_path_to(
		items[0] as Node
	)


func _add_record(record: Dictionary) -> void:
	var id := StringName(record["id"] as String)
	var is_found := SaveGame.has_record(id)
	var item := MenuItem.new(
		StringName(record["title"] as String) if is_found else &"record.locked", _toggle_voice
	)
	item.font_size = 32
	item.height = 50.0
	item.is_faint = not is_found
	item.focus_neighbor_left = ^"."
	item.focus_entered.connect(_show_record.bind(id))
	_items[id] = item
	_list.add_child(item)
	# To the right of every title lies its page.
	item.focus_neighbor_right = item.get_path_to(_page)


func _show_record(id: StringName) -> void:
	if id == _chosen:
		return
	_stop()
	_chosen = id
	_last_read = id
	_page.focus_neighbor_left = _page.get_path_to(_items[id])
	_page.show_record(RecordShelf.find(id), SaveGame.has_record(id))
	if _hear != null:
		_hear.visible = _can_be_heard()
		_hear.rename(&"record.play")


func _can_be_heard() -> bool:
	return SaveGame.has_record(_chosen) and ResourceLoader.exists(RecordShelf.VOICE % _chosen)


func _toggle_voice() -> void:
	if _voice.playing:
		_stop()
	elif _can_be_heard():
		_voice.stream = load(RecordShelf.VOICE % _chosen)
		_voice.play()
		_page.is_read_aloud = true
		_hear.rename(&"record.stop")


func _stop() -> void:
	_voice.stop()
	_page.is_read_aloud = false
	_page.progress = 0.0
	if _hear != null:
		_hear.rename(&"record.play")


func _fit() -> void:
	var is_narrow := size.x < _NARROW
	_shelf.custom_minimum_size.x = _NARROW_LIST_WIDTH if is_narrow else _LIST_WIDTH
