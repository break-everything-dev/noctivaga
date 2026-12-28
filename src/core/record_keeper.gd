class_name RecordKeeper
extends Node
## Unlocks Records as the journey touches what they are about, following
## [code]data/codex/records.json[/code]. Chapters only have to tell their beats and announce what
## was found.

const RECORDS := "res://data/codex/records.json"

## Records by what unlocks them, for example [code]reach/circle/first_fire[/code].
var _by_trigger: Dictionary[String, StringName] = {}


func _ready() -> void:
	if not FileAccess.file_exists(RECORDS):
		return
	for record: Dictionary in JsonFile.read_array(RECORDS):
		var unlock := record["unlock"] as Dictionary
		var how := unlock["how"] as String
		# Things and landmarks are named uniquely; beats only within their chapter.
		var place := "" if how == "find" else "%s/" % unlock["chapter"]
		_by_trigger["%s/%s%s" % [how, place, unlock["target"]]] = StringName(record["id"] as String)
	Events.beat_started.connect(_on_beat_started)
	Events.beat_finished.connect(_on_beat_finished)
	Events.landmark_seen.connect(_on_landmark_seen)
	Events.thing_found.connect(func(id: StringName) -> void: _try("find/%s" % id))


func _on_beat_started(chapter: StringName, beat: StringName) -> void:
	_try("reach/%s/%s" % [chapter, beat])


func _on_beat_finished(chapter: StringName, beat: StringName) -> void:
	_try("survive/%s/%s" % [chapter, beat])


func _on_landmark_seen(id: StringName) -> void:
	if Game.chapter != null:
		_try("look/%s/%s" % [Game.chapter.chapter_id, id])


func _try(trigger: String) -> void:
	if _by_trigger.has(trigger):
		SaveGame.unlock_record(_by_trigger[trigger])
