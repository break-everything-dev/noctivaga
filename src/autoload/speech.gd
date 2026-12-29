extends Node
## Speaks the story: voice lines, subtitles and sound captions.
##
## Lines are data ([code]data/script/*.json[/code]) and are named by id. Story lines wait for each
## other; barks are dropped when somebody is already talking. A line without a recording still runs
## at reading speed, so a missing file can never stall a scene.

signal _turn_passed
signal _line_ended
## Whoever waits for this has been left behind. See [method leave].
@warning_ignore("unused_signal")
signal _never

const SCRIPT_FOLDER := "res://data/script"
const VOICE_FOLDER := "res://assets/audio/voice"
const FLAT_CHANNELS: PackedStringArray = ["thought", "aether", "record", "hail"]

const _READING_SPEED := 15.0  # characters per second, a calm reading pace
const _SHORTEST_LINE := 1.4
const _BARK_COOLDOWN := 7.0
## Sets whose names begin like this are exchanges: spoken once, whole and in order.
const _EXCHANGE := "talk_"
## Sets that only fill a silence. They keep away from the story: nothing of the kind is said for a
## while after a story line, nor at the end of a chapter, whose last words belong to the script.
## What warns, answers or teaches is not among them and may always be said.
const _MUSINGS: PackedStringArray = [
	"idle_",
	"astray",
	"rest_",
	"talk_",
	"light_spent",
	"lost_them",
	"after_fight",
	"compass",
	"watch_from_tower",
	"throw_",
	"naani_encourages",
]
const _SILENCE_AFTER_STORY := 20.0
## About a minute of walking.
const _LAST_METRES := 130.0

## Goes up each time [method stop] is called, so that whoever is reading out several lines can
## tell that the rest is not wanted any more.
var hush_count := 0

var _lines: Dictionary[StringName, Dictionary] = {}
var _bark_sets: Dictionary[StringName, Array] = {}
var _bark_ready_at: Dictionary[StringName, float] = {}
var _beats: Dictionary[StringName, Array] = {}
var _flat := AudioStreamPlayer.new()
var _placed := AudioStreamPlayer3D.new()
var _next_ticket := 0
var _serving := 0
## Lines with a ticket below this one belong to a place that has been left. Except for the one
## being spoken, they are never said.
var _first_wanted := 0
var _is_closed := false
var _remaining := 0.0
var _clock := 0.0
## When the last line of the story ended.
var _story_until := -INF


func _ready() -> void:
	_flat.bus = &"Voice"
	_placed.bus = &"Voice"
	_placed.unit_size = 9.0
	add_child(_flat)
	add_child(_placed)
	TextCatalogue.install()
	for path in JsonFile.list(SCRIPT_FOLDER):
		var chapter := path.get_file().get_basename()
		for line: Dictionary in JsonFile.read_array(path):
			add_line(line)
			if line.has("beat"):
				_beats.get_or_add(_beat_key(chapter, line["beat"] as String), []).append(line)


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
	if _is_closed:
		await _never
	var ticket := _next_ticket
	_next_ticket += 1
	while _serving < ticket:
		await _turn_passed
		if ticket < _first_wanted:
			await _never
	if _serving > ticket:
		return  # stop() dismissed everyone who was waiting
	await _speak(_lines[line_id], at)
	if _serving == ticket:
		_serving = maxi(ticket + 1, _first_wanted)
		_turn_passed.emit()
	if ticket < _first_wanted:
		await _never


## Speaks a random line of a set, unless someone is speaking or the set was used just now. An
## exchange ([code]talk_*[/code]) is spoken whole, and only once. Returns true if it began.
func bark(set_id: StringName, at: Variant = null) -> bool:
	if _is_closed or not _bark_sets.has(set_id) or is_speaking():
		return false
	if _clock < _bark_ready_at.get(set_id, 0.0) or not _may_muse(set_id):
		return false
	if String(set_id).begins_with(_EXCHANGE):
		_bark_ready_at[set_id] = INF
		for line_id: StringName in _bark_sets[set_id]:
			say(line_id, at)
		return true
	_bark_ready_at[set_id] = _clock + _BARK_COOLDOWN
	say(_pick_bark(set_id), at)
	return true


## Speaks a random line of a set right after what is being said now, for remarks made of two
## parts, such as what Naani hears and where.
func bark_next(set_id: StringName, at: Variant = null) -> void:
	if _bark_sets.has(set_id):
		say(_pick_bark(set_id), at)


## Whether there is room for something that only fills a silence.
func _may_muse(set_id: StringName) -> bool:
	var is_musing := false
	for beginning in _MUSINGS:
		is_musing = is_musing or String(set_id).begins_with(beginning)
	if not is_musing:
		return true
	return _clock - _story_until > _SILENCE_AFTER_STORY and not _is_chapter_closing()


func _is_chapter_closing() -> bool:
	if Game.chapter == null or Game.chapter.player == null or Game.chapter.auto_path == null:
		return false
	var path := Game.chapter.auto_path
	# A place smaller than that, like the arena, has no last minute.
	var whole := path.distance_left(path.points()[0].global_position) if path.points() else 0.0
	var left := path.distance_left(Game.chapter.player.global_position)
	return left < _LAST_METRES and whole > _LAST_METRES * 2.0


## The lines of one moment of a chapter in the order they are spoken. See [method Chapter.tell].
func beat_lines(chapter: StringName, beat: StringName) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	lines.assign(_beats.get(_beat_key(chapter, beat), []) as Array)
	return lines


## Falls silent at once. Everyone awaiting a line carries on.
func stop() -> void:
	hush_count += 1
	_flat.stop()
	_placed.stop()
	_serving = _next_ticket
	if _remaining > 0.0:
		_remaining = 0.0
		_line_ended.emit()
	_turn_passed.emit()


## The place is being left in the middle of whatever was said there. Unlike after [method stop],
## those who wait for a line do not go on with their scene: it would play itself out in the next
## place. Nothing more is said until [method open]. With [param lets_finish] the line that is being
## spoken may end, across the dark between two chapters.
func leave(lets_finish: bool = false) -> void:
	_is_closed = true
	_first_wanted = _next_ticket
	if not lets_finish:
		hush_count += 1
		_flat.stop()
		_placed.stop()
		_serving = _next_ticket
		if _remaining > 0.0:
			_remaining = 0.0
			_line_ended.emit()


## Another place, where people may speak again. The quiet after a story line stays behind with it.
func open() -> void:
	_is_closed = false
	_story_until = -INF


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
	# The House takes his voice: the words are seen and nothing is heard, recording or not.
	if stream != null and not line.get("silent", false):
		seconds = stream.get_length()
		_play(stream, line["channel"] as String, at)
	# Records are read aloud from the menu, where everything else stands still.
	process_mode = PROCESS_MODE_ALWAYS if line["channel"] == "record" else PROCESS_MODE_PAUSABLE
	var announced := line.duplicate()
	announced["seconds"] = seconds
	Events.speech_started.emit(announced)
	_remaining = seconds + (line.get("after", 0.0) as float)
	await _line_ended
	if not line.has("set"):
		_story_until = _clock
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


## The first of the set moves to its end, so nothing is heard twice before all has been heard.
func _pick_bark(set_id: StringName) -> StringName:
	var lines := _bark_sets[set_id]
	var pick := randi() % maxi(lines.size() / 2, 1)
	var line_id: StringName = lines[pick]
	lines.remove_at(pick)
	lines.append(line_id)
	return line_id


func _beat_key(chapter: String, beat: String) -> StringName:
	return StringName("%s/%s" % [chapter, beat])
