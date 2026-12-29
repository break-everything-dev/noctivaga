extends Node
## Runs the journey: which chapter is on stage, pausing, difficulty, and what happens when the
## Wanderer is destroyed.

const CHAPTER_DATA := "res://data/chapters.json"
const SCENE_PATTERN := "res://src/chapters/%s/%s.tscn"

const _FADE := 0.35
## Time to see what happened before the retry. With both fades this stays well under 3 seconds.
const _MOURNING := 1.3

## The chapter on stage, or null while the title is shown.
var chapter: Chapter
## Fades and cutscene bars.
var veil := ScreenVeil.new()
## The chapter to stop after, for runs that play only one. Nothing is loaded behind it.
var last_chapter: StringName = &""

var difficulty: StringName:
	get:
		return StringName(Settings.get_value(&"game.difficulty") as String)
	set(value):
		Settings.set_value(&"game.difficulty", String(value))

var _order: Array[Dictionary] = []
var _scenes: Dictionary[StringName, PackedScene] = {}
var _is_changing := false
var _curtain_holds := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_order.assign(JsonFile.read_array(CHAPTER_DATA))
	add_child(veil)
	add_child(RecordKeeper.new())
	add_child(Attention.new())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and chapter != null and not _is_changing:
		set_paused(not is_paused())
		get_viewport().set_input_as_handled()


func start_new() -> void:
	SaveGame.start_over()
	await goto_chapter(StringName(_order[0]["id"] as String))


func resume() -> void:
	var progress := SaveGame.read()
	if not SaveGame.has_progress():
		await start_new()
		return
	await goto_chapter(
		StringName(progress["chapter"] as String), StringName(progress["checkpoint"] as String)
	)


## Puts a chapter on stage. An empty checkpoint means its beginning.
func goto_chapter(id: StringName, checkpoint: StringName = &"") -> void:
	if _is_changing:
		return
	_is_changing = true
	if not veil.is_covered():
		Speech.leave()
		await veil.cover(_FADE)
	Events.chapter_loading.emit(id, checkpoint)
	var scene := await _load_scene(id)
	while _curtain_holds > 0:
		await get_tree().process_frame
	if scene == null:
		push_error("No such chapter: %s" % id)
		_is_changing = false
		show_title()
		return
	_clear_stage()
	var next: Chapter = scene.instantiate()
	chapter = next
	get_tree().root.add_child(next)
	next.state = _saved_state(id, checkpoint)
	next.begin(checkpoint)
	set_paused(false)
	_is_changing = false
	Events.chapter_started.emit(id)
	# One frame hidden, so that shaders and first positions are never seen settling.
	await get_tree().process_frame
	await veil.uncover(_FADE)


## Keeps the stage dark while something is shown on it, such as the card of a chapter. Only works
## in answer to [signal Events.chapter_loading]. Every hold needs a [method release_curtain].
func hold_curtain() -> void:
	_curtain_holds += 1


func release_curtain() -> void:
	_curtain_holds = maxi(_curtain_holds - 1, 0)


## Ends the current chapter and moves on, or shows the title after the last.
func finish_chapter() -> void:
	if chapter == null:
		return
	var id := chapter.chapter_id
	Events.chapter_finished.emit(id)
	if id == last_chapter:
		return
	var next := _next_after(id)
	if next == &"":
		show_title()
		return
	SaveGame.write(&"", next)
	await goto_chapter(next)


## The Wanderer is destroyed: show it, then try again from the last checkpoint.
func destroyed(cause: StringName) -> void:
	if _is_changing or chapter == null:
		return
	if Settings.get_value(&"game.invulnerable"):
		chapter.player.return_to_safe_ground()
		return
	_is_changing = true
	Events.player_destroyed.emit(cause)
	var id := chapter.chapter_id
	var progress := SaveGame.read()
	var checkpoint := &""
	if progress["chapter"] == String(id):
		checkpoint = StringName(progress["checkpoint"] as String)
	Speech.leave()
	await get_tree().create_timer(_MOURNING, false).timeout
	await veil.cover(_FADE)
	Speech.open()
	Speech.bark(_words_of_defeat())
	_is_changing = false
	await goto_chapter(id, checkpoint)


## For those who are stuck or have had enough of a fight: goes on from the next checkpoint, or
## with the next chapter after the last.
func skip_encounter() -> void:
	if _is_changing or chapter == null:
		return
	var next := chapter.next_checkpoint()
	if next == &"":
		finish_chapter()
		return
	SaveGame.write(next, chapter.chapter_id, chapter.state)
	await goto_chapter(chapter.chapter_id, next)


## Back to the title. The interface shows it when it hears that no chapter is on stage.
func show_title() -> void:
	Speech.leave()
	await veil.cover(_FADE)
	_clear_stage()
	set_paused(false)
	Audio.music(&"title")
	Events.title_entered.emit()
	await veil.uncover(_FADE)


func is_paused() -> bool:
	return get_tree().paused


func set_paused(paused: bool) -> void:
	if paused == get_tree().paused:
		return
	get_tree().paused = paused
	Events.pause_changed.emit(paused)


## Ids of all chapters in the order of the journey.
func chapter_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry in _order:
		ids.append(StringName(entry["id"] as String))
	return ids


## Takes in a chapter that was started on its own from the editor.
func adopt(orphan: Chapter) -> void:
	if chapter == null and orphan.is_inside_tree():
		chapter = orphan
		orphan.begin(&"")
		Events.chapter_started.emit(orphan.chapter_id)


## Starts loading the chapter after this one, so that the change is quick. Call it near the end.
func prepare_next() -> void:
	if chapter == null or chapter.chapter_id == last_chapter:
		return
	var next := _next_after(chapter.chapter_id)
	if next != &"" and not _scenes.has(next):
		ResourceLoader.load_threaded_request(SCENE_PATTERN % [next, next])


func quit() -> void:
	get_tree().quit()


## He is telling this story, so he cannot have died here: he corrects himself on the black. The
## words run on while the chapter comes back.
func _words_of_defeat() -> StringName:
	if chapter.player.bond.is_carrying():
		return &"destroyed_carrying"
	var is_alone := get_tree().get_first_node_in_group(Bond.COMPANION_GROUP) == null
	return &"destroyed" if is_alone else &"destroyed_together"


## Takes the old place away, together with whatever scene was being played in it.
func _clear_stage() -> void:
	Audio.hush(0.0, 0.1)
	Audio.listening(false)
	Speech.leave(true)
	veil.letterbox(false, 0.0)
	Events.cutscene_changed.emit(false)
	if chapter != null:
		chapter.get_parent().remove_child(chapter)
		chapter.queue_free()
		chapter = null
	Speech.open()


## Keeps only the current scene in memory: a retry is instant, and memory stays flat.
func _load_scene(id: StringName) -> PackedScene:
	if _scenes.has(id):
		return _scenes[id]
	var path := SCENE_PATTERN % [id, id]
	if not ResourceLoader.exists(path):
		return null
	ResourceLoader.load_threaded_request(path)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	_scenes.clear()
	if scene != null:
		_scenes[id] = scene
	return scene


func _next_after(id: StringName) -> StringName:
	var ids := chapter_ids()
	var index := ids.find(id)
	return ids[index + 1] if index >= 0 and index + 1 < ids.size() else &""


## State belongs to one checkpoint; starting anywhere else starts clean.
func _saved_state(id: StringName, checkpoint: StringName) -> Dictionary:
	var progress := SaveGame.read()
	if progress["chapter"] == String(id) and progress["checkpoint"] == String(checkpoint):
		return progress["state"]
	return {}
