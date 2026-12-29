class_name TitleScreen
extends MenuScreen
## The great dark, the single light, the name, and a horizon. The ember of the menu is a traveller:
## it walks along the horizon from one choice to the next.
##
## The world may supply a scene to stand behind it, see [member backdrop_scene].

const _WIDTH_SHARE := 0.62
const _WIDEST := 1240.0
const _NAME_AT := 0.44
## Size of the choices and the room between them, and how far both may shrink to keep to one line.
const _CHOICE_SIZE := 38
const _LEAST_CHOICE_SIZE := 26
const _GAP := 54
const _LEAST_GAP := 26
## Seconds after opening at which things come up: light, name, choices.
const _LIGHT_AT := 0.4
const _NAME_FROM := 1.8
const _CHOICES_FROM := 3.0
const _RISE := 1.4

## The long opening is shown once; after that the title is simply there.
static var _was_seen := false

## A 3D scene with its own camera, shown instead of the drawn backdrop. Its light must stand at half
## the width and [constant TitleBackdrop.LIGHT_AT] of the height, and its horizon at
## [constant TitleBackdrop.HORIZON_AT]. If its root has a method [code]beat(weight)[/code], that is
## called with every beat of the Word.
@export var backdrop_scene: PackedScene

var _backdrop := TitleBackdrop.new()
var _scene: Node
var _horizon := Control.new()
var _name := Wordmark.new()
var _subtitle := Label.new()
var _choices := HFlowContainer.new()
var _place := Label.new()
var _foot_note := Label.new()
var _age := 0.0


func _init() -> void:
	super()
	backdrop = Backdrop.NONE


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	_build()
	resized.connect(_arrange)
	_arrange()
	if _was_seen:
		_age = _CHOICES_FROM + _RISE
	_was_seen = true
	_rise()


func _exit_tree() -> void:
	if _scene != null:
		_scene.queue_free()


func _process(delta: float) -> void:
	_age += delta
	_rise()


func _input(event: InputEvent) -> void:
	# Whoever is in a hurry sees everything at once; the press still counts.
	if event.is_pressed() and not event is InputEventMouseMotion:
		_age = maxf(_age, _CHOICES_FROM + _RISE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_name.tint = Look.color(self, &"text")


func first_focus() -> Control:
	return _choices.get_child(0) as Control


## There is nothing behind the title but the night: going back only points at the way out.
func go_back() -> void:
	(_choices.get_child(-1) as Control).grab_focus()


func returned() -> void:
	# Progress or chapters may have changed meanwhile.
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	_add_choices()
	_arrange()
	_last_focus = null


func _build() -> void:
	_backdrop.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_backdrop)
	if backdrop_scene != null:
		_scene = backdrop_scene.instantiate()
		get_tree().root.add_child.call_deferred(_scene)
		_backdrop.self_modulate.a = 0.0
		if _scene.has_method(&"beat"):
			_backdrop.beaten.connect(func(weight: float) -> void: _scene.call(&"beat", weight))
	_horizon.set_anchors_preset(PRESET_FULL_RECT)
	_horizon.mouse_filter = MOUSE_FILTER_IGNORE
	_horizon.draw.connect(_draw_horizon)
	add_child(_horizon)
	_name.tint = Look.color(self, &"text")
	add_child(_name)
	_subtitle.text = tr(&"game.subtitle")
	_subtitle.theme_type_variation = &"Reading"
	_choices.alignment = FlowContainer.ALIGNMENT_CENTER
	_choices.add_theme_constant_override("h_separation", _GAP)
	_place.theme_type_variation = &"Quiet"
	_foot_note.theme_type_variation = &"Quiet"
	_foot_note.text = tr(&"system.load_failed" if SaveGame.is_unreadable else &"game.after")
	for label: Label in [_subtitle, _place, _foot_note]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(label)
	add_child(_choices)
	_add_choices()


func _add_choices() -> void:
	if SaveGame.has_progress():
		_add(&"menu.continue", Game.resume)
	_add(&"menu.new", _start_new)
	if Game.chapter_ids().any(SaveGame.has_chapter):
		_add(&"menu.chapters", func() -> void: screen_requested.emit(ChaptersScreen.new()))
	_add(&"menu.records", func() -> void: screen_requested.emit(RecordsScreen.new()))
	_add(&"menu.options", func() -> void: screen_requested.emit(OptionsScreen.new()))
	_add(&"menu.credits", func() -> void: screen_requested.emit(CreditsScreen.new()))
	_add(&"menu.quit", Game.quit)
	var items := _choices.get_children()
	for index in items.size():
		var item := items[index] as Control
		var next := items[(index + 1) % items.size()] as Control
		for side: Side in [SIDE_RIGHT, SIDE_BOTTOM]:
			item.set_focus_neighbor(side, item.get_path_to(next))
		for side: Side in [SIDE_LEFT, SIDE_TOP]:
			next.set_focus_neighbor(side, next.get_path_to(item))


func _add(text_id: StringName, deed: Callable) -> void:
	var item := MenuItem.new(text_id, deed)
	item.stance = MenuItem.Stance.BENEATH
	item.font_size = _CHOICE_SIZE
	item.ember_line = _choices
	item.focus_entered.connect(_show_place.bind(text_id))
	_choices.add_child(item)


## Beneath the choices: where the journey would go on.
func _show_place(text_id: StringName) -> void:
	_place.text = ""
	if text_id == &"menu.continue":
		var id := SaveGame.read()["chapter"] as String
		_place.text = TextCatalogue.find(StringName("chapter.%s.title" % id))
		_put_place.call_deferred()


## It stands under the word it belongs to.
func _put_place() -> void:
	var item := _choices.get_child(0) as Control
	var wide := (
		(
			_place
			. get_theme_font(&"font")
			. get_string_size(_place.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL)
			. x
		)
		+ 8.0
	)
	var middle := _choices.position.x + item.position.x + item.size.x / 2.0
	_place.size = Vector2(wide, 36.0)
	_place.position = Vector2(
		maxf(middle - wide / 2.0, size.x * 0.03),
		minf(_choices.position.y + _choices_height() + 6.0, size.y - 40.0)
	)


func _choices_height() -> float:
	return _choices.get_combined_minimum_size().y


func _arrange() -> void:
	var wide := minf(size.x * _WIDTH_SHARE, _WIDEST)
	var high := Wordmark.height_for(wide)
	_put(_name, size.y * _NAME_AT - high / 2.0, wide, high)
	_subtitle.add_theme_font_size_override(
		"font_size", Look.fitting_size(Look.DISPLAY, _subtitle.text, Look.READING, size.x * 0.9)
	)
	_put(_subtitle, size.y * _NAME_AT + high / 2.0 + 26.0, size.x * 0.9, 50.0)
	var horizon := size.y * TitleBackdrop.HORIZON_AT
	_fit_choices(size.x * 0.92)
	_put(_choices, horizon, size.x * 0.92, 64.0)
	_put_place.call_deferred()
	_put(_foot_note, size.y - 58.0, size.x * 0.9, 36.0)
	# If the choices need two lines after all, the foot of the screen is theirs.
	_foot_note.visible = _choices.position.y + _choices_height() < size.y - 100.0


## One line of choices is a road; two are a list. So they shrink before they wrap.
func _fit_choices(room: float) -> void:
	var items := _choices.get_children()
	for step in _CHOICE_SIZE - _LEAST_CHOICE_SIZE + 1:
		var share := float(step) / (_CHOICE_SIZE - _LEAST_CHOICE_SIZE)
		var gap := roundi(lerpf(_GAP, _LEAST_GAP, share))
		var wide := gap * (items.size() - 1.0)
		for item: MenuItem in items:
			item.font_size = _CHOICE_SIZE - step
			wide += item.get_minimum_size().x
		_choices.add_theme_constant_override("h_separation", gap)
		if wide <= room:
			break
	for item: MenuItem in items:
		item.update_minimum_size()


func _put(control: Control, top: float, wide: float, high: float) -> void:
	control.position = Vector2((size.x - wide) / 2.0, top)
	control.size = Vector2(wide, high)


func _rise() -> void:
	_backdrop.set_light(_share(_LIGHT_AT))
	_name.modulate.a = _share(_NAME_FROM)
	_subtitle.modulate.a = _share(_NAME_FROM + 0.6)
	# Until the choices come there is only the light in the Tower.
	ember_strength = _share(_CHOICES_FROM)
	for part: Control in [_choices, _place, _foot_note]:
		part.modulate.a = _share(_CHOICES_FROM)
	_horizon.queue_redraw()


func _share(from: float) -> float:
	return smoothstep(0.0, 1.0, (_age - from) / _RISE)


## The horizon, along which the ember walks.
func _draw_horizon() -> void:
	var y := size.y * TitleBackdrop.HORIZON_AT
	var wide := size.x * 0.46 * _share(_CHOICES_FROM - 0.6)
	var middle := size.x / 2.0
	var ink := Look.color(self, &"line_strong")
	for side: float in [-1.0, 1.0]:
		_horizon.draw_polyline_colors(
			[
				Vector2(middle, y),
				Vector2(middle + side * wide * 0.6, y),
				Vector2(middle + side * wide, y)
			],
			[Color(ink, 0.75), Color(ink, 0.6), Color(ink, 0.0)],
			1.5,
			true
		)


func _start_new() -> void:
	if not SaveGame.has_progress():
		_choose_difficulty()
		return
	screen_requested.emit(
		ConfirmBand.new(
			tr(&"confirm.new_title"), tr(&"confirm.new_text"), _choose_difficulty, &"menu.begin"
		)
	)


func _choose_difficulty() -> void:
	if FirstRunScreen.has_chosen_way:
		FirstRunScreen.has_chosen_way = false
		Game.start_new()
	else:
		screen_requested.emit(DifficultyScreen.new(Game.start_new))
