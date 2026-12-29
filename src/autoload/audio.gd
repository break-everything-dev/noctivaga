extends Node
## Everything that makes a sound, except voices (see [Speech]).
##
## Callers name a sound and a place and never touch players or files. A sound that does not exist
## yet is silent rather than an error, so that play and audio can be built side by side.

## A sound was played. For tools that write down what a player hears.
signal sounded(id: StringName)

const MUSIC_DATA := "res://data/audio/music.json"
const AMBIENCE_FOLDER := "res://assets/audio/ambience"

const _PLACED_VOICES := 28
const _FLAT_VOICES := 8
const _SILENT_DB := -60.0
## What listening does to the ordinary world: quieter and duller, never gone.
const _LISTEN_DB := -13.0
const _LISTEN_CUTOFF := 900.0
const _OPEN_CUTOFF := 20500.0
const _LISTEN_TIME := 0.35

var _bank := SoundBank.new()
var _music_data: Dictionary = {}
var _placed: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _next_placed := 0
var _next_flat := 0
var _decks: Array[MusicDeck] = []
var _ambiences: Array[AudioStreamPlayer] = []
var _ambience_id: StringName = &""
var _intensity := 0.0
var _hush := 0.0
var _listen := 0.0
var _hush_tween: Tween
var _listen_tween: Tween


func _ready() -> void:
	if FileAccess.file_exists(MUSIC_DATA):
		_music_data = JsonFile.read_dictionary(MUSIC_DATA).get("cues", {})
	for index in _PLACED_VOICES:
		var player := AudioStreamPlayer3D.new()
		player.attenuation_filter_cutoff_hz = 9000.0
		_placed.append(player)
		add_child(player)
	for index in _FLAT_VOICES:
		_flat.append(AudioStreamPlayer.new())
		add_child(_flat[index])
	for index in 2:
		var deck := MusicDeck.new()
		deck.process_mode = Node.PROCESS_MODE_ALWAYS
		_decks.append(deck)
		add_child(deck)
		var ambience_player := AudioStreamPlayer.new()
		ambience_player.bus = &"Ambience"
		_ambiences.append(ambience_player)
		add_child(ambience_player)


func _process(delta: float) -> void:
	for deck in _decks:
		deck.follow(_intensity, delta)


## Plays a sound once. [param at] is a [Vector3], a [Node3D] (its position now) or null for a
## sound without a place. [param gain_db] is added to the level in the sound data. What is farther
## from the ear than the sound carries takes no voice from what can be heard, and has no caption.
func sfx(id: StringName, at: Variant = null, gain_db: float = 0.0) -> void:
	var stream := _bank.pick(id)
	if stream == null:
		return
	var entry := _bank.describe(id)
	if at != null and not _carries(at, entry["reach"] as float):
		return
	sounded.emit(id)
	var pitch := randf_range(1.0 - (entry["pitch"] as float), 1.0 + (entry["pitch"] as float))
	if at == null:
		var flat := _flat[_next_flat]
		_next_flat = (_next_flat + 1) % _FLAT_VOICES
		flat.stream = stream
		flat.bus = entry["bus"] as String
		flat.volume_db = entry["db"] as float + gain_db
		flat.pitch_scale = pitch
		flat.play()
	else:
		var placed := _placed[_next_placed]
		_next_placed = (_next_placed + 1) % _PLACED_VOICES
		_place(placed, stream, entry)
		placed.volume_db += gain_db
		placed.pitch_scale = pitch
		placed.global_position = (at as Node3D).global_position if at is Node3D else at
		placed.play()
	if not (entry["caption"] as String).is_empty():
		Speech.caption(StringName(entry["caption"] as String), at)


## Starts a looping sound that belongs to [param node] and ends with it. Returns the player as a
## handle for volume and pitch, or null if the sound does not exist.
func loop(id: StringName, node: Node3D) -> AudioStreamPlayer3D:
	var stream := _bank.pick(id)
	if stream == null:
		return null
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	var player := AudioStreamPlayer3D.new()
	_place(player, stream, _bank.describe(id))
	node.add_child(player)
	# Many copies of one loop must not beat against each other.
	player.play(randf() * stream.get_length())
	return player


## Crossfades to a cue; an empty cue fades to silence. Asking for the current cue does nothing.
## Stems that belong to somebody in the scene, such as a voice humming, sound from [param at].
func music(cue: StringName, fade: float = 3.0, at: Node3D = null) -> void:
	var current := _current_deck()
	if current.cue == cue:
		return
	if current.cue != &"":
		current.fade_out(fade)
	if cue == &"":
		return
	if not _music_data.has(String(cue)):
		_bank.missing[cue] = true
		return
	var next := _decks[1] if current == _decks[0] else _decks[0]
	var place := maxf(fposmod(current.heard_position(), MusicDeck.BAR), 0.0)
	next.start(cue, _music_data[String(cue)] as Dictionary, _intensity, fade, at, place)


## How urgent the music is, from 0 to 1. Stems come in as it rises.
func intensity(amount: float) -> void:
	_intensity = clampf(amount, 0.0, 1.0)


## Seconds into the current cue as the player hears it, for play that moves to the beat.
func music_time() -> float:
	return _current_deck().heard_position()


## The cue that is playing, or empty.
func music_cue() -> StringName:
	return _current_deck().cue


## The background bed that is playing, or empty.
func ambience_id() -> StringName:
	return _ambience_id


## Crossfades to a background bed; an empty id fades to silence.
func ambience(id: StringName, fade: float = 4.0) -> void:
	if id == _ambience_id:
		return
	_ambience_id = id
	var old := _ambiences[0]
	var new := _ambiences[1]
	_ambiences.reverse()
	var stream := SoundBank.load_stream("%s/%s.ogg" % [AMBIENCE_FOLDER, id], true)
	if stream == null and id != &"":
		_bank.missing[id] = true
	if stream == null and not old.playing:
		return
	var tween := create_tween().set_parallel()
	if stream != null:
		new.stream = stream
		new.volume_linear = 0.0
		new.play()
		tween.tween_property(new, "volume_linear", 1.0, fade)
	if old.playing:
		tween.tween_property(old, "volume_linear", 0.0, fade)
		tween.chain().tween_callback(old.stop)


## Takes sound out of the ordinary world: 0 is normal, 1 is silence.
func hush(amount: float, time: float = 1.0) -> void:
	if _hush_tween != null:
		_hush_tween.kill()
	_hush_tween = create_tween()
	_hush_tween.tween_method(_set_hush, _hush, clampf(amount, 0.0, 1.0), maxf(time, 0.01))


## Turns the Night-Hearing mix on or off.
func listening(on: bool) -> void:
	if _listen_tween != null:
		_listen_tween.kill()
	_listen_tween = create_tween()
	_listen_tween.tween_method(_set_listen, _listen, 1.0 if on else 0.0, _LISTEN_TIME)


## Sounds that were asked for but do not exist, for the QA run.
func missing_ids() -> Array[StringName]:
	return _bank.missing.keys()


func _carries(at: Variant, reach: float) -> bool:
	var ear: Node3D = get_viewport().get_audio_listener_3d()
	if ear == null:
		ear = get_viewport().get_camera_3d()
	var place := (at as Node3D).global_position if at is Node3D else at as Vector3
	return ear == null or reach <= 0.0 or ear.global_position.distance_to(place) <= reach


func _current_deck() -> MusicDeck:
	return _decks[0] if _decks[0].cue != &"" else _decks[1]


func _place(player: AudioStreamPlayer3D, stream: AudioStream, entry: Dictionary) -> void:
	player.stream = stream
	player.bus = entry["bus"] as String
	player.volume_db = entry["db"] as float
	player.max_distance = entry["reach"] as float
	player.unit_size = entry["size"] as float


func _set_hush(amount: float) -> void:
	_hush = amount
	_mix_world()


func _set_listen(amount: float) -> void:
	_listen = amount
	_mix_world()


func _mix_world() -> void:
	var bus := AudioServer.get_bus_index(&"World")
	var filter := AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	var hush_db := maxf(linear_to_db(1.0 - _hush), _SILENT_DB)
	AudioServer.set_bus_volume_db(bus, hush_db + _LISTEN_DB * _listen)
	AudioServer.set_bus_effect_enabled(bus, 0, _listen > 0.0 or _hush > 0.0)
	var dullness := maxf(_listen, _hush)
	# Pitch is heard in octaves, so the filter moves in octaves too.
	filter.cutoff_hz = _OPEN_CUTOFF * pow(_LISTEN_CUTOFF / _OPEN_CUTOFF, dullness)
