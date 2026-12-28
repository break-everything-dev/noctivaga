class_name SoundBank
extends RefCounted
## Finds sound files and their mix data by id.
##
## Files follow the naming in docs/ASSETS.md ([code]sfx/<id>_<n>.ogg[/code]), so a new variant is
## picked up by simply existing. [code]data/audio/sfx.json[/code] only holds what differs from the
## defaults below.

const SFX_DATA := "res://data/audio/sfx.json"
const SFX_FOLDER := "res://assets/audio/sfx"

const _DEFAULTS := {
	"bus": "SFX",  # one of the buses in data/audio/bus_layout.tres
	"db": 0.0,  # gain
	"pitch": 0.05,  # random pitch spread, 0.05 is plus or minus five per cent
	"reach": 45.0,  # metres after which it is silent
	"size": 6.0,  # metres within which it keeps full volume
	"loop": false,
	"caption": "",  # text id shown when sound captions are on
}

## Ids that were asked for and do not exist. The QA run prints them.
var missing: Dictionary[StringName, bool] = {}

var _data: Dictionary = {}
var _streams: Dictionary[StringName, Array] = {}
var _last_pick: Dictionary[StringName, int] = {}


func _init() -> void:
	if FileAccess.file_exists(SFX_DATA):
		_data = JsonFile.read_dictionary(SFX_DATA)


## Mix data for [param id], complete with defaults.
func describe(id: StringName) -> Dictionary:
	var entry := _DEFAULTS.duplicate()
	entry.merge(_data.get(String(id), {}) as Dictionary, true)
	return entry


## A random variant that is not the one heard last, or null if there is no such sound.
func pick(id: StringName) -> AudioStream:
	if not _streams.has(id):
		_streams[id] = _find_variants(id)
	var variants := _streams[id]
	if variants.is_empty():
		missing[id] = true
		return null
	var index := randi() % variants.size()
	if variants.size() > 1 and index == _last_pick.get(id, -1):
		index = (index + 1) % variants.size()
	_last_pick[id] = index
	return variants[index]


## Loads a stream and sets whether it loops, which depends on use and not on the file.
static func load_stream(path: String, looping: bool) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = looping
	return stream


func _find_variants(id: StringName) -> Array[AudioStream]:
	var variants: Array[AudioStream] = []
	var looping := describe(id)["loop"] as bool
	var number := 1
	while true:
		var stream := load_stream("%s/%s_%d.ogg" % [SFX_FOLDER, id, number], looping)
		if stream == null:
			break
		variants.append(stream)
		number += 1
	return variants
