extends Node
## Speaks the story: voice lines, subtitles and sound captions.
##
## Lines are data ([code]data/script/*.json[/code]) and are named by id. Story lines wait for each
## other; barks are dropped when somebody is already talking. A line without a recording still runs
## at reading speed, so a missing file can never stall a scene.

signal _turn_passed
signal _line_ended

const SCRIPT_FOLDER := "res://data/script"
const VOICE_FOLDER := "res://assets/audio/voice"
const FLAT_CHANNELS: PackedStringArray = ["thought", "aether", "record", "hail"]

const _READING_SPEED := 15.0  # characters per second, a calm reading pace
const _SHORTEST_LINE := 1.4
const _BARK_COOLDOWN := 7.0

var _lines: Dictionary[StringName, Dictionary] = {}
var _bark_sets: Dictionary[StringName, Array] = {}
var _bark_ready_at: Dictionary[StringName, float] = {}
var _flat := AudioStreamPlayer.new()
var _placed := AudioStreamPlayer3D.new()
var _next_ticket := 0
var _serving := 0
var _remaining := 0.0
var _clock := 0.0


func _ready() -> void:
	_flat.bus = &"Voice"
	_placed.bus = &"Voice"
	_placed.unit_size = 9.0
	add_child(_flat)
	add_child(_placed)
	TextCatalogue.install()
	for path in JsonFile.list(SCRIPT_FOLDER):
		for line: Dictionary in JsonFile.read_array(path):
			add_line(line)


func _process(delta: float) -> void:
	_clock += delta
	if _remaining > 0.0:
		_remaining -= delta
		if _remaining <= 0.0:
			_line_ended.emit()


## Speaks a line and returns when it is over. [param at] is who or where: a [Node3D], a
## [Vector3], or null.
func say(line_id: StringName, at: Variant = null) -> void:
	if not _lines.has(line_id):
		push_warning("No such line: %s" % line_id)
		return
	var ticket := _next_ticket
	_next_ticket += 1
	while _serving < ticket:
		await _turn_passed
	if _serving > ticket:
		return  # stop() dismissed everyone who was waiting
	await _speak(_lines[line_id], at)
	if _serving == ticket:
		_serving += 1
		_turn_passed.emit()


## Speaks a random line of a set, unless someone is speaking or the set was used just now.
## Returns true if it was spoken.
func bark(set_id: StringName, at: Variant = null) -> bool:
	if not _bark_sets.has(set_id) or is_speaking():
		return false
	if _clock < _bark_ready_at.get(set_id, 0.0):
		return false
	_bark_ready_at[set_id] = _clock + _BARK_COOLDOWN
	say(_bark_sets[set_id].pick_random() as StringName, at)
	return true


## Falls silent at once. Everyone awaiting a line carries on.
func stop() -> void:
	_flat.stop()
	_placed.stop()
	_serving = _next_ticket
	if _remaining > 0.0:
		_remaining = 0.0
		_line_ended.emit()
	_turn_passed.emit()


func is_speaking() -> bool:
	return _serving < _next_ticket


## The line with this id (see docs/ARCHITECTURE.md, section 7), or an empty dictionary.
func find_line(line_id: StringName) -> Dictionary:
	return _lines.get(line_id, {})


## Adds a line to the script. Lines from the data files are added at the start.
func add_line(line: Dictionary) -> void:
	var id := StringName(line["id"] as String)
	if _lines.has(id):
		push_error("Two lines share the id %s" % id)
	line["id"] = id
	line["channel"] = line.get("channel", "spoken")
	_lines[id] = line
	if line.has("set"):
		var set_id := StringName(line["set"] as String)
		if not _bark_sets.has(set_id):
			_bark_sets[set_id] = []
		_bark_sets[set_id].append(id)


## Describes a sound for those who cannot hear it. [param text_id] is looked up in data/text.
func caption(text_id: StringName, at: Variant = null) -> void:
	var text := TextCatalogue.find(text_id)
	if not text.is_empty():
		Events.captioned.emit(text, at)


func _speak(line: Dictionary, at: Variant) -> void:
	var id := line["id"] as StringName
	var stream := SoundBank.load_stream("%s/%s.ogg" % [VOICE_FOLDER, id], false)
	var seconds := reading_time(line["text"] as String)
	if stream != null:
		seconds = stream.get_length()
		_play(stream, line["channel"] as String, at)
	# Records are read aloud from the menu, where everything else stands still.
	process_mode = PROCESS_MODE_ALWAYS if line["channel"] == "record" else PROCESS_MODE_PAUSABLE
	var announced := line.duplicate()
	announced["seconds"] = seconds
	Events.speech_started.emit(announced)
	_remaining = seconds + (line.get("after", 0.0) as float)
	await _line_ended
	Events.speech_finished.emit(id)


## How long a line without a recording is shown.
static func reading_time(text: String) -> float:
	return maxf(text.length() / _READING_SPEED, _SHORTEST_LINE)


func _play(stream: AudioStream, channel: String, at: Variant) -> void:
	var bus := &"Aether" if channel == "aether" else &"Voice"
	if at == null or channel in FLAT_CHANNELS:
		_flat.bus = bus
		_flat.stream = stream
		_flat.play()
		return
	_placed.stream = stream
	_placed.global_position = (at as Node3D).global_position if at is Node3D else at
	_placed.play()
