class_name MusicDeck
extends Node
## Plays one cue as a stack of synchronised stems whose levels follow the intensity.
##
## Two decks take turns, so one cue can fade out while the next fades in. A stem marked
## [code]positional[/code] can be heard from a place in the world, such as a woman humming.

const FOLDER := "res://assets/audio/music"
const SILENT_DB := -60.0
## All music keeps the time of the Master-Word: one figure is one bar, in seconds.
const BAR := 3.6
## How fast stems follow the intensity, in full scale per second. Music should breathe, not jump.
const FOLLOW_SPEED := 0.6

var cue: StringName = &""

var _flat := AudioStreamPlayer.new()
var _placed: AudioStreamPlayer3D
var _stems: AudioStreamSynchronized
var _layers: Array[Dictionary] = []
var _levels := PackedFloat32Array()
var _placed_index := -1
var _volume := 0.0
var _tween: Tween


func _ready() -> void:
	_flat.bus = &"Music"
	add_child(_flat)


## Starts [param new_cue]. [param entry] is its entry in data/audio/music.json. Positional stems
## sound from [param at], or like the others if that is null. [param place_in_bar] is where in its
## bar the cue before this one stands: a looping cue enters there, so that the beat never stumbles.
func start(
	new_cue: StringName,
	entry: Dictionary,
	intensity: float,
	fade: float,
	at: Node3D = null,
	place_in_bar: float = 0.0
) -> void:
	_drop()
	cue = new_cue
	_stems = AudioStreamSynchronized.new()
	for layer: Dictionary in entry.get("layers", []):
		_add_layer(layer, entry.get("loop", true) as bool, intensity, at)
	_flat.stream = _stems
	_set_volume(0.0)
	var from := place_in_bar if (entry.get("loop", true) as bool) else 0.0
	if _stems.stream_count > 0:
		_flat.play(from)
	if _placed != null:
		_placed.play(from)
	_fade_to(1.0, fade)


func fade_out(fade: float) -> void:
	cue = &""
	_fade_to(0.0, fade)
	_tween.tween_callback(_drop)


## Moves every stem towards its level for [param intensity].
func follow(intensity: float, delta: float) -> void:
	if _layers.is_empty():
		return
	for index in _layers.size():
		_levels[index] = move_toward(
			_levels[index], level_at(_layers[index], intensity), FOLLOW_SPEED * delta
		)
	_apply_levels()


## Seconds into the cue as the listener hears it.
func heard_position() -> float:
	if not _flat.playing:
		return 0.0
	return (
		_flat.get_playback_position()
		+ AudioServer.get_time_since_last_mix()
		- AudioServer.get_output_latency()
	)


## Level of a stem, 0 to 1. [code]fade_in[/code] and [code]fade_out[/code] are ranges of the
## intensity over which it comes and goes.
static func level_at(layer: Dictionary, intensity: float) -> float:
	var level := 1.0
	if layer.has("fade_in"):
		var from := layer["fade_in"] as Array
		if (from[1] as float) > 0.0:
			level = smoothstep(from[0] as float, from[1] as float, intensity)
	if layer.has("fade_out"):
		var to := layer["fade_out"] as Array
		level *= 1.0 - smoothstep(to[0] as float, to[1] as float, intensity)
	return level


func _add_layer(layer: Dictionary, looping: bool, intensity: float, at: Node3D) -> void:
	var stem := SoundBank.load_stream(FOLDER.path_join(layer["file"] as String), looping)
	if stem == null:
		return
	if layer.get("positional", false) and at != null:
		_placed = AudioStreamPlayer3D.new()
		_placed.bus = &"Music"
		_placed.unit_size = 8.0
		_placed.stream = stem
		at.add_child(_placed)
		_placed_index = _layers.size()
	elif _stems.stream_count < AudioStreamSynchronized.MAX_STREAMS:
		_stems.stream_count += 1
		_stems.set_sync_stream(_stems.stream_count - 1, stem)
	else:
		return
	_layers.append(layer)
	_levels.append(level_at(layer, intensity))


func _apply_levels() -> void:
	var slot := 0
	for index in _layers.size():
		var gain := maxf(linear_to_db(_levels[index]), SILENT_DB)
		if index == _placed_index:
			if is_instance_valid(_placed):
				_placed.volume_db = maxf(gain + linear_to_db(_volume), SILENT_DB)
		else:
			_stems.set_sync_stream_volume(slot, gain)
			slot += 1


func _set_volume(volume: float) -> void:
	_volume = volume
	_flat.volume_linear = volume
	_apply_levels()


func _fade_to(level: float, seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_volume, _volume, level, maxf(seconds, 0.01))


func _drop() -> void:
	_flat.stop()
	if is_instance_valid(_placed):
		_placed.queue_free()
	_placed = null
	_placed_index = -1
	_layers.clear()
	_levels.clear()
