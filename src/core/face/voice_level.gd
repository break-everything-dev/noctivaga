class_name VoiceLevel
extends RefCounted
## How loud a recording is from moment to moment, read ahead of the ear.
##
## A second playback of the same recording is decoded in step with the first and heard by nobody.
## So a mouth moves the same way every time, whatever the volume, the bus or the distance, and it
## costs a few microseconds a frame, only while somebody speaks.

## Loudness at which a mouth begins to move, and at which it is as open as it gets.
const _QUIET_DB := -36.0
const _LOUD_DB := -13.0
## Zero crossings a second between a dark vowel and a hiss.
const _DARK := 900.0
const _HISS := 5200.0

## 0 silence, 1 a loud vowel.
var loudness := 0.0
## 0 a dark, round sound, 1 a hiss.
var sharpness := 0.0

var _playback: AudioStreamPlayback


func _init(stream: AudioStream) -> void:
	_playback = stream.instantiate_playback()
	_playback.start()


## Listens to the next [param seconds].
func advance(seconds: float) -> void:
	var count := int(AudioServer.get_mix_rate() * seconds)
	if count <= 0 or not _playback.is_playing():
		loudness = 0.0
		return
	var energy := 0.0
	var crossings := 0
	var last := 0.0
	for sample in _playback.mix_audio(1.0, count):
		var value := sample.x
		energy += value * value
		if value * last < 0.0:
			crossings += 1
		last = value
	var level := linear_to_db(sqrt(energy / count))
	loudness = clampf(inverse_lerp(_QUIET_DB, _LOUD_DB, level), 0.0, 1.0)
	sharpness = clampf(inverse_lerp(_DARK, _HISS, crossings / seconds), 0.0, 1.0)
