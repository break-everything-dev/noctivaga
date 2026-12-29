class_name Interface
extends Node
## The whole interface: the display in play, subtitles, cards and menus, each on its own layer.
##
## It lives as long as the game does and decides only what is shown when. It listens to [Events] and
## calls [Game], [Settings], [SaveGame] and [Audio]; it never reaches into a chapter.

const TITLE := preload("res://src/ui/title/title_screen.tscn")

## Records were opened from play, not from the pause menu.
var _is_reading := false
## Why the game paused by itself, if it did.
var _note := ""
## The journey is over: the credits come before the title.
var _is_ending := false

@onready var hud: Hud = %Hud
@onready var subtitles: Subtitles = %Subtitles
@onready var cards: Cards = %Cards
@onready var menus: MenuStack = %MenuStack


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	MenuInput.install()
	%Speech.theme = Look.night()
	Events.title_entered.connect(_on_title_entered)
	Events.chapter_loading.connect(
		func(_id: StringName, _checkpoint: StringName) -> void: menus.fade_out()
	)
	Events.chapter_started.connect(func(_id: StringName) -> void: menus.close_all())
	Events.chapter_finished.connect(_on_chapter_finished)
	Events.pause_changed.connect(_on_pause_changed)
	Settings.changed.connect(_on_setting_changed)
	menus.emptied.connect(_on_menus_emptied)
	(%InputWatch as InputWatch).pad_lost.connect(_on_pad_lost)
	if DisplayServer.is_dark_mode_supported():
		DisplayServer.set_system_theme_change_callback(_refresh_theme)


func _unhandled_input(event: InputEvent) -> void:
	var may_read := Game.chapter != null and not (Game.is_paused() or Game.is_changing())
	if event.is_action_pressed(&"records") and may_read:
		get_viewport().set_input_as_handled()
		_is_reading = true
		Game.set_paused(true)


func _on_title_entered() -> void:
	if not Settings.get_value(&"interface.set_up") and not CommandLine.current().is_automated():
		menus.start_with(FirstRunScreen.new(_show_title))
		return
	_show_title()
	if _is_ending:
		_is_ending = false
		menus.open(CreditsScreen.new())


func _show_title() -> void:
	menus.start_with(TITLE.instantiate() as TitleScreen)


func _on_chapter_finished(id: StringName) -> void:
	_is_ending = id == Game.chapter_ids()[-1]


func _on_pause_changed(paused: bool) -> void:
	if not paused:
		menus.close_all()
	elif _is_reading:
		menus.start_with(RecordsScreen.new())
	else:
		menus.start_with(PauseScreen.new(hud.objective.wording(), _note))
	_is_reading = false
	_note = ""


## The last menu was closed: play goes on.
func _on_menus_emptied() -> void:
	if Game.chapter == null:
		return
	Game.set_paused(false)
	if DisplayServer.get_name() != "headless" and not CommandLine.current().is_automated():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == &"interface.theme":
		_refresh_theme()


func _refresh_theme() -> void:
	menus.theme = Look.chosen()


## Nobody should be hunted because a battery ran out.
func _on_pad_lost() -> void:
	if Game.chapter != null and not Game.is_paused():
		_note = tr(&"system.pad_lost")
		Game.wait_for_player()
