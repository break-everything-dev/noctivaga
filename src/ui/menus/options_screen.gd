class_name OptionsScreen
extends MenuScreen
## Every option, built from [method Settings.describe]: a page for each category, a row for each
## setting, and at the right what the chosen one does.

## Categories in the order of the pages. New ones that are not listed come after these.
const _ORDER: PackedStringArray = [
	"game", "controls", "bindings", "video", "audio", "comfort", "interface"
]
## Settings the game keeps for itself.
const _HIDDEN := "internal"
const _LIST_SHARE := 1.7

## The page to open first.
var first_page := ""

var _pages: PackedStringArray = []
var _tabs: TabStrip
var _scroll := ScrollContainer.new()
var _list := RuledList.new()
var _detail := OptionDetail.new()
var _header := BindingHeader.new()


func _init(page := "") -> void:
	super()
	first_page = page
	engraving = 0.6


func _build() -> void:
	add_heading(tr(&"menu.options"))
	_pages = _find_pages()
	var names := PackedStringArray()
	for page in _pages:
		names.append(tr(StringName("category.%s" % page)))
	_tabs = TabStrip.new(names)
	_tabs.current = maxi(_pages.find(first_page), 0)
	_tabs.turned.connect(func(_index: int) -> void: _fill(false))
	column.add_child(_tabs)
	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 60)
	column.add_child(body)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = _LIST_SHARE
	left.add_child(_header)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.add_child(_list)
	left.add_child(_scroll)
	body.add_child(left)
	body.add_child(_detail)
	_fill(true)
	add_hint(&"menu_extra", &"menu.reset_one", _restore_chosen)
	add_hint(&"ui_cancel", &"menu.back", go_back)


func first_focus() -> Control:
	return _list.get_child(0) as Control


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	for direction: int in [-1, 1]:
		if event.is_action_pressed(&"menu_next" if direction > 0 else &"menu_previous"):
			get_viewport().set_input_as_handled()
			_tabs.turn(direction)
			if not _tabs.has_focus():
				first_focus().grab_focus()


func _find_pages() -> PackedStringArray:
	var found := PackedStringArray()
	for spec in Settings.describe():
		if spec["category"] not in found and spec["category"] != _HIDDEN:
			found.append(spec["category"] as String)
	var ordered := PackedStringArray()
	for page in _ORDER:
		if page in found:
			ordered.append(page)
	for page in found:
		if page not in ordered:
			ordered.append(page)
	return ordered


func _fill(is_first: bool) -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var page := _pages[_tabs.current]
	_header.visible = page == "bindings"
	for spec in Settings.describe():
		if spec["category"] != page:
			continue
		var row := OptionRow.create(spec)
		row.focus_entered.connect(_detail.show_option.bind(spec))
		if row is BindingRow:
			(row as BindingRow).capture_requested.connect(_capture)
		_list.add_child(row)
	var reset := _list.add_item(&"menu.reset", _ask_reset)
	reset.font_size = Look.READING
	reset.focus_entered.connect(
		_detail.show_text.bind(tr(&"menu.reset"), tr(&"confirm.reset_text"))
	)
	_join()
	_scroll.scroll_vertical = 0
	_last_focus = null
	if not is_first and not _tabs.has_focus() and get_viewport().gui_get_focus_owner() == null:
		first_focus().grab_focus()
	if _tabs.has_focus():
		_detail.show_text(tr(StringName("category.%s" % page)), "")


## The strip and the list form one ring.
func _join() -> void:
	var first := _list.get_child(0) as Control
	var last := _list.get_child(-1) as Control
	_tabs.focus_neighbor_bottom = _tabs.get_path_to(first)
	_tabs.focus_neighbor_top = _tabs.get_path_to(last)
	first.focus_neighbor_top = first.get_path_to(_tabs)
	last.focus_neighbor_bottom = last.get_path_to(_tabs)


func _restore_chosen() -> void:
	var chosen := get_viewport().gui_get_focus_owner()
	if chosen is OptionRow:
		(chosen as OptionRow).restore()


func _ask_reset() -> void:
	screen_requested.emit(
		ConfirmBand.new(
			tr(&"confirm.reset_title"), tr(&"confirm.reset_text"), _reset, &"menu.reset"
		)
	)


func _reset() -> void:
	Settings.reset()
	# Whoever resets the options has seen the first questions already.
	Settings.set_value(&"interface.set_up", true)


func _capture(row: BindingRow, pad: bool) -> void:
	var capture := BindingCapture.new(row.action(), pad)
	capture.captured.connect(_take_binding.bind(row.action()))
	screen_requested.emit(capture)


func _take_binding(event: InputEvent, action: StringName) -> void:
	var other := BindingBook.conflict(action, event)
	if other == &"":
		BindingBook.bind(action, event)
		return
	var deed := func() -> void:
		BindingBook.release(other, event)
		BindingBook.bind(action, event)
	var text := tr(&"confirm.binding_text").format({"action": BindingBook.label_of(other)})
	screen_requested.emit(
		ConfirmBand.new(
			tr(&"confirm.binding_title"), text, deed, &"menu.yes", {"key": Glyph.from_event(event)}
		)
	)
