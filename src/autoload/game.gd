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

## True while a chapter is begun again from its last checkpoint. What was heard before is not told
## again then.
var is_retrying := false

var difficulty: StringName:
	get:
		return StringName(Settings.get_value(&"game.difficulty") as String)
	set(value):
		Settings.set_value(&"game.difficulty", String(value))

var _order: Array[Dictionary] = []
var _scenes: Dictionary[StringName, PackedScene] = {}
## A change of what is on stage is under way: a fade, a chapter being read, or the moment after he
## is destroyed. It belongs to whoever began it and holds the newest number; whoever wakes up from
## an await and finds a newer one has been overtaken and does nothing more.
var _change := 0
var _is_changing := false
var _curtain_holds := 0
## The player went away while something was changing. The game waits as soon as that is done.
var _is_player_away := false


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
	if _is_changing:
		return
	var first := chapter_ids()[0]
	SaveGame.start_over()
	SaveGame.write(&"", first)
	await goto_chapter(first)


func resume() -> void:
	if _is_changing:
		return
	var progress := SaveGame.read()
	if not SaveGame.has_progress():
		await start_new()
		return
	var id := StringName(progress["chapter"] as String)
	if id in chapter_ids():
		await goto_chapter(id, StringName(progress["checkpoint"] as String))
		return
	# Saved by another version: the farthest chapter that is known, and nothing is forgotten.
	push_warning("The saved journey is in an unknown chapter: %s" % id)
	var open := chapter_ids().filter(SaveGame.has_chapter)
	await goto_chapter(open.back() if not open.is_empty() else chapter_ids()[0])


## Puts a chapter on stage. An empty checkpoint means its beginning. While another change is under
## way nothing happens.
func goto_chapter(id: StringName, checkpoint: StringName = &"") -> void:
	if not _is_changing:
		await _put_on_stage(id, checkpoint, _begin_change())


## Keeps the stage dark while something is shown on it, such as the card of a chapter. Only works
## in answer to [signal Events.chapter_loading]. Every hold needs a [method release_curtain].
func hold_curtain() -> void:
	_curtain_holds += 1


func release_curtain() -> void:
	_curtain_holds = maxi(_curtain_holds - 1, 0)


## Ends the current chapter and moves on, or shows the title after the last.
func finish_chapter() -> void:
	if chapter == null or _is_changing:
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
	var change := _begin_change()
	Events.player_destroyed.emit(cause)
	Speech.leave()
	await get_tree().create_timer(_MOURNING, false).timeout
	if change != _change:
		return
	await veil.cover(_FADE)
	if change != _change:
		return
	Speech.open()
	Speech.bark(_words_of_defeat())
	await _begin_again(change)


## Begins again from the last checkpoint because the player wants to. The same as after being
## destroyed, without the mourning.
func retry() -> void:
	if not _is_changing and chapter != null:
		await _begin_again(_begin_change())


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


## Back to the title, whatever else is under way. The interface shows it when it hears that no
## chapter is on stage.
func show_title() -> void:
	var change := _begin_change()
	Speech.leave()
	await veil.cover(_FADE)
	if change != _change:
		return
	_clear_stage()
	_is_changing = false
	_is_player_away = false
	set_paused(false)
	Audio.music(&"title")
	Events.title_entered.emit()
	if change == _change:
		await veil.uncover(_FADE)


## True while the stage is being changed. Nothing else can be begun until it is done, except going
## back to the title.
func is_changing() -> bool:
	return _is_changing


func is_paused() -> bool:
	return get_tree().paused


## Stops play or lets it go on. It cannot be stopped in the middle of a change, see
## [method wait_for_player].
func set_paused(paused: bool) -> void:
	if paused == get_tree().paused or (paused and _is_changing):
		return
	get_tree().paused = paused
	Events.pause_changed.emit(paused)


## The player has gone away without a word. Play stops now, or as soon as it would begin.
func wait_for_player() -> void:
	_is_player_away = _is_changing
	if chapter != null:
		set_paused(true)


## He is back before play has begun, so it need not wait.
func welcome_player() -> void:
	_is_player_away = false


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


## Takes over whatever change is under way and returns the number of the new one.
func _begin_change() -> int:
	_change += 1
	_is_changing = true
	_curtain_holds = 0
	is_retrying = false
	return _change


## Awaited code checks after every wait whether [param change] is still the newest.
func _put_on_stage(id: StringName, checkpoint: StringName, change: int) -> void:
	if not veil.is_covered():
		Speech.leave()
		await veil.cover(_FADE)
		if change != _change:
			return
	Events.chapter_loading.emit(id, checkpoint)
	var scene := await _load_scene(id)
	while _curtain_holds > 0 and change == _change:
		await get_tree().process_frame
	if change != _change:
		return
	if scene == null:
		push_error("No such chapter: %s" % id)
		show_title()
		return
	_clear_stage()
	chapter = scene.instantiate()
	get_tree().root.add_child(chapter)
	chapter.state = _saved_state(id, checkpoint)
	chapter.begin(checkpoint)
	_is_changing = false
	is_retrying = false
	set_paused(false)
	Events.chapter_started.emit(id)
	if _is_player_away:
		wait_for_player()
	# One frame hidden, so that shaders and first positions are never seen settling.
	await get_tree().process_frame
	if change == _change:
		await veil.uncover(_FADE)


## The chapter once more, from the last checkpoint reached in it.
func _begin_again(change: int) -> void:
	is_retrying = true
	var id := chapter.chapter_id
	var progress := SaveGame.read()
	var is_saved_here: bool = progress["chapter"] == String(id)
	var checkpoint := StringName(progress["checkpoint"] as String) if is_saved_here else &""
	await _put_on_stage(id, checkpoint, change)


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
	if _scenes.has(id):
		return _scenes[id]  # a change that was overtaken has fetched it meanwhile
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
