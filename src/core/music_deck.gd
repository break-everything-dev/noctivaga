class_name MusicDeck
extends AudioStreamPlayer
## Plays one cue as a stack of synchronised stems whose volumes follow the intensity.
##
## Two decks take turns, so one cue can fade out while the next fades in.

const SILENT_DB := -60.0
## How fast stems follow the intensity, in full scale per second. Music should breathe, not jump.
const FOLLOW_SPEED := 0.6

var cue: StringName = &""

var _stems: AudioStreamSynchronized
## Intensity at which each stem has fully come in.
var _thresholds := PackedFloat32Array()
var _stem_levels := PackedFloat32Array()
var _tween: Tween


## Starts [param new_cue]. [param layers] is a list of [code]{"name", "from"}[/code].
func start(new_cue: StringName, layers: Array, intensity: float, fade: float) -> void:
	cue = new_cue
	_stems = AudioStreamSynchronized.new()
	_thresholds.clear()
	_stem_levels.clear()
	for layer: Dictionary in layers:
		var path := "res://assets/audio/music/%s_%s.ogg" % [new_cue, layer["name"]]
		var stem := SoundBank.load_stream(path, layer.get("loop", true) as bool)
		if stem == null or _thresholds.size() == AudioStreamSynchronized.MAX_STREAMS:
			continue
		_stems.stream_count = _thresholds.size() + 1
		_stems.set_sync_stream(_thresholds.size(), stem)
		_thresholds.append(layer.get("from", 0.0) as float)
		_stem_levels.append(_level_at(_thresholds.size() - 1, intensity))
	_apply_levels()
	stream = _stems
	volume_db = SILENT_DB
	if not _thresholds.is_empty():
		play()
	_fade_to(1.0, fade)


func fade_out(fade: float) -> void:
	cue = &""
	_fade_to(0.0, fade)
	_tween.tween_callback(stop)


## Moves every stem towards its level for [param intensity].
func follow(intensity: float, delta: float) -> void:
	if not playing:
		return
	for index in _thresholds.size():
		_stem_levels[index] = move_toward(
			_stem_levels[index], _level_at(index, intensity), FOLLOW_SPEED * delta
		)
	_apply_levels()


func _level_at(index: int, intensity: float) -> float:
	var threshold := _thresholds[index]
	if threshold <= 0.0:
		return 1.0
	# Each stem comes in over the quarter below its threshold.
	return smoothstep(threshold - 0.25, threshold, intensity)


func _apply_levels() -> void:
	for index in _stem_levels.size():
		_stems.set_sync_stream_volume(index, maxf(linear_to_db(_stem_levels[index]), SILENT_DB))


func _fade_to(level: float, seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "volume_linear", level, maxf(seconds, 0.01))
