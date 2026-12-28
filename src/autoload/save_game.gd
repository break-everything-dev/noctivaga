extends Node
## One progress file: where the Wanderer is, what the chapter remembers, and what has been found.
##
## Written atomically with one backup, so neither a crash nor a full disk can lose the journey.

const PATH := "user://progress.json"
const BACKUP := "user://progress.bak.json"
const VERSION := 1

var _progress: Dictionary = {}
## Automated runs keep progress in memory, so a test never overwrites a real journey.
var _in_memory := false


func _ready() -> void:
	_in_memory = CommandLine.current().is_automated()
	_progress = _empty()
	if not _in_memory:
		_progress.merge(_read_file(), true)


## Remembers a checkpoint of the current chapter. [param state] is whatever the chapter needs to
## rebuild itself; it must survive JSON (no engine types).
func write(checkpoint: StringName, chapter: StringName = &"", state: Dictionary = {}) -> void:
	if chapter != &"":
		_progress["chapter"] = String(chapter)
		_unlock("chapters", chapter)
	_progress["checkpoint"] = String(checkpoint)
	_progress["state"] = state.duplicate(true)
	_store()


## The saved progress: chapter, checkpoint, state, journey, chapters, records.
func read() -> Dictionary:
	return _progress.duplicate(true)


func has_progress() -> bool:
	return not (_progress["chapter"] as String).is_empty()


## Returns true the first time a record is unlocked.
func unlock_record(id: StringName) -> bool:
	if not _unlock("records", id):
		return false
	_store()
	Events.record_unlocked.emit(id)
	return true


func has_record(id: StringName) -> bool:
	return String(id) in (_progress["records"] as Array)


## Remembers something for the rest of the journey, across chapters, such as whether the youth was
## saved. It is written with the next checkpoint.
func remember(key: StringName, value: Variant) -> void:
	(_progress["journey"] as Dictionary)[String(key)] = value


func recall(key: StringName, fallback: Variant = null) -> Variant:
	return (_progress["journey"] as Dictionary).get(String(key), fallback)


## Chapters that may be chosen from the menu.
func has_chapter(id: StringName) -> bool:
	return String(id) in (_progress["chapters"] as Array)


## Forgets the current journey but keeps unlocked chapters and records.
func start_over() -> void:
	_progress["chapter"] = ""
	_progress["checkpoint"] = ""
	_progress["state"] = {}
	_progress["journey"] = {}
	_store()


func wipe() -> void:
	_progress = _empty()
	if _in_memory:
		return
	for path: String in [PATH, BACKUP]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _empty() -> Dictionary:
	return {
		"version": VERSION,
		"chapter": "",
		"checkpoint": "",
		"state": {},
		"journey": {},
		"chapters": [],
		"records": [],
	}


func _unlock(list: String, id: StringName) -> bool:
	var unlocked := _progress[list] as Array
	if String(id) in unlocked:
		return false
	unlocked.append(String(id))
	return true


func _store() -> void:
	if _in_memory:
		return
	if FileAccess.file_exists(PATH):
		DirAccess.copy_absolute(PATH, BACKUP)
	var error := JsonFile.write_atomically(PATH, _progress)
	if error != OK:
		push_warning("Could not save progress: %s" % error_string(error))


func _read_file() -> Dictionary:
	for path: String in [PATH, BACKUP]:
		if not FileAccess.file_exists(path):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) == OK and _is_usable(json.data):
			return json.data
		push_warning("Unreadable progress file, trying the backup: %s" % path)
	return {}


func _is_usable(data: Variant) -> bool:
	if data is not Dictionary:
		return false
	var progress := data as Dictionary
	if int(progress.get("version", 0)) != VERSION:
		return false
	var expected := _empty()
	for key: String in expected:
		# JSON has one number type, so only the containers and strings are compared.
		if key != "version" and typeof(progress.get(key)) != typeof(expected[key]):
			return false
	return true
