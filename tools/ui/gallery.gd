extends Node
## Renders the interface without a game behind it: one picture for every name in --shots.
##
##   tools/ui/gallery.sh OUT_DIR SIZE THEME [NAME,NAME...] [--long] [--scale=1.5]
##
## --long makes every text about 40% longer, as German or Finnish would.
##
## A sheet is a method called [code]_sheet_<name>[/code]. It builds a situation, waits as long as
## it needs and returns; the picture is taken then.

const INTERFACE := preload("res://src/ui/interface.tscn")
const TRUE_WORD := preload("res://data/tuning/word/true.tres")

var _out := ""
var _theme := "night"
var _only := PackedStringArray()
var _scale := 1.0


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var value := argument.get_slice("=", 1)
		if argument.begins_with("--out="):
			_out = value
		elif argument.begins_with("--theme="):
			_theme = value
		elif argument.begins_with("--only="):
			_only = value.split(",", false)
		elif argument.begins_with("--scale="):
			_scale = value.to_float()
		elif argument == "--long":
			_lengthen_everything()
	Settings.persistent = false
	_prepare()
	_run.call_deferred()


func _run() -> void:
	# Nothing is drawn while time passes, so a long wait costs little.
	RenderingServer.render_loop_enabled = false
	for method in get_method_list():
		var id := (method["name"] as String).trim_prefix("_sheet_")
		if id == method["name"] or (not _only.is_empty() and id not in _only):
			continue
		await call("_sheet_" + id)
		await _picture(id)
		for child in get_children():
			child.queue_free()
		Game.veil.uncover(0.0)
		TutorialPrompt.forget()
		Input.action_release(&"interact")
		_prepare()
		await get_tree().process_frame
	get_tree().quit()


func _prepare() -> void:
	Settings.reset()
	Settings.set_value(&"interface.theme", _theme)
	Settings.set_value(&"interface.scale", _scale)


## Doubles vowels until a text is 40% longer. Names of actions in braces stay as they are.
func _lengthen_everything() -> void:
	var long := Translation.new()
	long.locale = "de"
	for path in JsonFile.list(TextCatalogue.FOLDER):
		var texts := JsonFile.read_dictionary(path)
		for id: String in texts:
			long.add_message(id, _lengthened(texts[id] as String))
	TranslationServer.add_translation(long)
	TranslationServer.set_locale("de")
	for spec in Settings.describe():
		spec["label"] = _lengthened(spec["label"] as String)
		spec["text"] = _lengthened(spec["text"] as String)


func _lengthened(text: String) -> String:
	var long := ""
	var is_token := false
	for letter in text:
		is_token = (is_token or letter == "{") and letter != "}"
		long += letter
		if not is_token and letter in "aeiou" and long.length() < text.length() * 1.4:
			long += letter
	return long


func _picture(id: String) -> void:
	RenderingServer.render_loop_enabled = true
	for frame in 2:
		await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	var picture := get_viewport().get_texture().get_image()
	var file := "%s/%s_%s_%d.png" % [_out, id, _theme, picture.get_width()]
	picture.save_png(file)
	print("SHEET ", file.get_file())


func _pass(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.theme = Look.chosen()
	var ground := ColorRect.new()
	ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(ground)
	add_child(page)
	ground.color = Look.color(page, &"ground")
	return page


func _sheet_glyphs() -> void:
	var page := _page()
	var list := VBoxContainer.new()
	list.position = Vector2(80, 60)
	list.size = Vector2(1700, 900)
	list.add_theme_constant_override("separation", 14)
	page.add_child(list)
	for pad: int in [0, 1, 2, 3]:
		InputWatch.is_pad = pad > 0
		InputWatch.family = maxi(pad - 1, 0) as InputWatch.Family
		for text: String in [
			"{move} {look} {sprint} {crouch} {dodge} {strike} {spin} {listen} {call} {throw}",
			"{interact} {hand} {frame} {guide} {pause} {records} {skip} {look_up} {accept} {cancel}",
			"Hold {listen} to hush the world and hear the aether. While you listen, tap {call} in time.",
		]:
			var line := PromptText.new()
			line.text = text
			line.font_size = 34
			line.alignment = HORIZONTAL_ALIGNMENT_LEFT
			line.longest_line = 1700
			list.add_child(line)
	InputWatch.is_pad = false
	InputWatch.family = InputWatch.Family.LETTERS
	await _pass(0.1)


# --- In play ---


## A stand-in for the Night Land: enough depth and light to judge words against.
func _stage() -> Interface:
	var world := Node3D.new()
	add_child(world)
	var surroundings := WorldEnvironment.new()
	surroundings.environment = Environment.new()
	surroundings.environment.background_mode = Environment.BG_COLOR
	surroundings.environment.background_color = Color(0.022, 0.03, 0.04)
	surroundings.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surroundings.environment.ambient_light_color = Color(0.32, 0.4, 0.5)
	surroundings.environment.ambient_light_energy = 0.35
	world.add_child(surroundings)
	var camera := Camera3D.new()
	camera.fov = 68.0
	camera.position = Vector3(0.6, 1.7, 3.0)
	world.add_child(camera)
	_block(world, Vector3(0, -0.5, 0), Vector3(400, 1, 400), Color(0.2, 0.19, 0.18))
	_block(world, Vector3(-0.2, 0.9, 0), Vector3(0.5, 1.8, 0.35), Color(0.35, 0.37, 0.4))
	for index in 14:
		var side := -1.0 if index % 2 == 0 else 1.0
		var at := Vector3(side * (5.0 + index * 1.7), 0.8, -6.0 - index * 5.0)
		_block(world, at, Vector3(2.0 + index % 3, 2.0 + index % 4, 2.0), Color(0.24, 0.24, 0.26))
	var fire := OmniLight3D.new()
	fire.position = Vector3(7, 0.6, -13)
	fire.light_color = Color(1.0, 0.4, 0.15)
	fire.light_energy = 6.0
	fire.omni_range = 13.0
	world.add_child(fire)
	var interface: Interface = INTERFACE.instantiate()
	add_child(interface)
	var wanderer := Node3D.new()
	world.add_child(wanderer)
	Events.player_ready.emit(wanderer)
	Events.chapter_started.emit(&"circle")
	return interface


func _block(world: Node3D, at: Vector3, extent: Vector3, color: Color) -> void:
	var block := MeshInstance3D.new()
	block.mesh = BoxMesh.new()
	(block.mesh as BoxMesh).size = extent
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	block.material_override = surface
	block.position = at
	world.add_child(block)


func _caller(at: Vector3, kind: String) -> AetherSource:
	var caller := AetherSource.new()
	caller.rhythm = load("res://data/tuning/word/%s.tres" % kind)
	caller.position = at
	add_child(caller)
	return caller


func _say(text: String, speaker: String, channel: String, seconds := 8.0, more := {}) -> void:
	var line := {
		"id": &"gallery", "text": text, "speaker": speaker, "channel": channel, "seconds": seconds
	}
	line.merge(more)
	Events.speech_started.emit(line)


## The four kinds of call side by side, at the moment when all have been heard to the end.
func _sheet_listening() -> void:
	_stage()
	Events.listening_changed.emit(true)
	var callers: Array[AetherSource] = [
		_caller(Vector3(-13, 3, -20), "true"),
		_caller(Vector3(-2, 5, -34), "hollow"),
		_caller(Vector3(13, 4, -24), "stumbling"),
		_caller(Vector3(30, 2, -6), "mute"),
		_caller(Vector3(-8, 2, 14), "true"),
	]
	await _pass(0.5)
	for caller in callers:
		caller.send_call()
	_say("Good night, whoever you aren't. We are still here.", "naani", "aether")
	await _pass(2.15)


func _sheet_calling() -> void:
	var interface := _stage()
	Events.listening_changed.emit(true)
	_caller(Vector3(9, 3, -24), "true").send_call()
	await _pass(1.0)
	Events.interactable_focused.emit(null)
	Events.hint_requested.emit(&"tutorial.call")
	_say("I answered by no name.", "wanderer", "thought")
	await _pass(1.1)
	interface.set_meta(&"kept", true)


func _sheet_entry_wait() -> void:
	_stage()
	Events.listening_changed.emit(true)
	Events.word_entry_started.emit(TRUE_WORD)
	Events.hint_requested.emit(&"tutorial.call_again")
	await _pass(1.05)


func _sheet_entry_tap() -> void:
	_stage()
	Events.listening_changed.emit(true)
	Events.word_entry_started.emit(TRUE_WORD)
	await _pass(1.0)
	Events.word_entry_tapped.emit(0, 0.0, true)
	await _pass(0.94)
	Events.word_entry_tapped.emit(1, 0.04, true)
	await _pass(0.47)
	Events.word_entry_tapped.emit(2, -0.08, true)
	_say("Say it properly.", "naani", "spoken")
	await _pass(0.12)


func _sheet_play() -> void:
	Settings.set_value(&"interface.captions", true)
	Settings.set_value(&"game.classic_hud", true)
	_stage()
	var gate := Interactable.new()
	gate.prompt_id = &"prompt.spyglass"
	Events.interactable_focused.emit(gate)
	Events.vigour_changed.emit(0.72)
	Events.diskos_changed.emit(58.0, false)
	Events.hint_requested.emit(&"tutorial.fight")
	Events.captioned.emit("Hounds baying", Vector3(-40, 0, -10))
	Events.captioned.emit("A growl, close", Vector3(6, 0, 12))
	Events.checkpoint_reached.emit(&"fire")
	Events.record_unlocked.emit(&"rec_diskos")
	_say(
		"She died first. Then I did. The sun took longer, and there was nobody left to be sorry for it.",
		"wanderer",
		"thought"
	)
	await _pass(1.5)
	gate.free()


func _sheet_danger() -> void:
	_stage()
	var hound := Node3D.new()
	add_child(hound)
	hound.position = Vector3(-14, 0, 2)
	var humpt := Node3D.new()
	add_child(humpt)
	humpt.position = Vector3(20, 0, -14)
	Events.awareness_changed.emit(hound, Senses.Awareness.HUNTING)
	Events.awareness_changed.emit(humpt, Senses.Awareness.UNEASY)
	Events.objective_changed.emit(&"objective.reach_first_fire")
	Events.guide_pulsed.emit(Vector3.ZERO, Vector3(0.25, 0, -1).normalized())
	await _pass(1.0)


func _sheet_danger_strong() -> void:
	Settings.set_value(&"game.awareness_indicator", "strong")
	Settings.set_value(&"interface.subtitle_size", 1.6)
	await _sheet_danger()
	_say("Two of them. No, three. I had been counting the wind.", "wanderer", "spoken")
	Events.cutscene_changed.emit(true)
	Events.skip_progressed.emit(0.6)
	await _pass(0.5)


func _sheet_pause() -> void:
	var interface := _stage()
	interface.menus.open(PauseScreen.new("Reach the fire in the moss"))
	await _pass(1.0)


func _sheet_confirm() -> void:
	var interface := _stage()
	interface.menus.open(PauseScreen.new("Reach the fire in the moss"))
	interface.menus.open(
		ConfirmBand.new(
			tr(&"confirm.to_title_title"), tr(&"confirm.to_title_text"), func() -> void: pass
		)
	)
	await _pass(1.0)


func _sheet_card() -> void:
	var interface := _stage()
	Game.veil.cover(0.0)
	interface.cards.chapter.begin(&"last_mile")
	await _pass(4.0)


func _sheet_death() -> void:
	var interface := _stage()
	interface.cards.death.begin(&"giant")
	await _pass(1.2)


func _sheet_loading() -> void:
	var interface := _stage()
	Game.veil.cover(0.0)
	interface.cards.loading.begin()
	await _pass(1.9)


# --- Menus ---


## The interface without a stage behind it. The journey stands in chapter three.
func _menus() -> MenuStack:
	SaveGame.wipe()
	for id: StringName in Game.chapter_ids().slice(0, 4):
		SaveGame.write(&"", id)
	for index in RecordShelf.all().size():
		if index % 3 != 2:
			SaveGame.unlock_record(StringName(RecordShelf.all()[index]["id"] as String))
	var interface: Interface = INTERFACE.instantiate()
	add_child(interface)
	return interface.menus


func _title() -> TitleScreen:
	return Interface.TITLE.instantiate() as TitleScreen


## The Word goes out after 0.7 seconds; its rings need a moment to come down.
func _sheet_title() -> void:
	_menus().open(_title())
	await _pass(8.8)


func _sheet_title_word() -> void:
	_menus().open(_title())
	await _pass(10.3)


func _sheet_title_dark() -> void:
	_menus().open(_title())
	await _pass(14.4)


func _sheet_title_new() -> void:
	var stack := _menus()
	SaveGame.wipe()
	stack.open(_title())
	await _pass(9.4)


func _options(page: String, steps: int) -> void:
	var stack := _menus()
	stack.open(OptionsScreen.new(page))
	await _pass(0.2)
	for step in steps:
		var chosen := get_viewport().gui_get_focus_owner()
		chosen.find_valid_focus_neighbor(SIDE_BOTTOM).grab_focus()
	await _pass(1.2)


func _sheet_options_play() -> void:
	await _options("game", 2)


func _sheet_options_bindings() -> void:
	await _options("bindings", 9)


func _sheet_options_picture() -> void:
	await _options("video", 5)


func _sheet_options_reading() -> void:
	await _options("interface", 3)


func _sheet_records() -> void:
	var stack := _menus()
	stack.open(RecordsScreen.new())
	await _pass(0.2)
	get_viewport().gui_get_focus_owner().find_valid_focus_neighbor(SIDE_BOTTOM).grab_focus()
	await _pass(1.0)


func _sheet_chapters() -> void:
	_menus().open(ChaptersScreen.new())
	await _pass(1.2)


func _sheet_difficulty() -> void:
	_menus().open(DifficultyScreen.new(func() -> void: pass))
	await _pass(1.2)


func _first_run(page: int) -> void:
	var screen := FirstRunScreen.new(func() -> void: pass)
	_menus().open(screen)
	for step in page:
		await _pass(0.1)
		screen._list.get_child(-1).pressed.emit()
	await _pass(1.2)


func _sheet_first_1() -> void:
	await _first_run(0)


func _sheet_first_2() -> void:
	await _first_run(1)


func _sheet_first_3() -> void:
	InputWatch.is_pad = true
	await _first_run(2)
	InputWatch.is_pad = false


func _sheet_first_4() -> void:
	await _first_run(3)


func _sheet_credits() -> void:
	_menus().open(CreditsScreen.new())
	await _pass(1.0)


func _sheet_capture() -> void:
	var stack := _menus()
	stack.open(OptionsScreen.new("bindings"))
	stack.open(BindingCapture.new(&"listen", false))
	await _pass(0.8)


func _sheet_presences() -> void:
	_stage()
	Events.listening_changed.emit(true)
	for at: Vector3 in [
		Vector3(-7, 1, -12),
		Vector3(-9, 1, -14),
		Vector3(8, 1, -38),
		Vector3(3, 1, -9),
		Vector3(20, 1, 9)
	]:
		var life := AetherSource.new()
		life.position = at
		add_child(life)
	await _pass(1.42)


func _sheet_title_opening() -> void:
	TitleScreen._was_seen = false
	_menus().open(_title())
	await _pass(2.7)


func _sheet_credits_middle() -> void:
	_menus().open(CreditsScreen.new())
	await _pass(24.0)


## Holding down runs them through quickly; at the end they wait.
func _sheet_credits_end() -> void:
	_menus().open(CreditsScreen.new())
	Input.action_press(&"ui_down")
	await _pass(9.0)
	Input.action_release(&"ui_down")


func _sheet_hold() -> void:
	_stage()
	var fire := Interactable.new()
	fire.prompt_id = &"prompt.rest"
	fire.hold_seconds = 1.0
	Events.interactable_focused.emit(fire)
	await _pass(0.4)
	Input.action_press(&"interact")
	await _pass(0.6)
	fire.free()
