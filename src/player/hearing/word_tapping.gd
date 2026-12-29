class_name WordTapping
extends Node
## Lets the player beat the Word with a button until it is right.
##
## Every failure widens the window a little: nobody should be stopped by a sense of rhythm.

signal _succeeded

const _TAP_ACTIONS: Array[StringName] = [&"call", &"interact", &"strike"]
const _WIDER_PER_FAILURE := 0.04
const _WIDEST := 0.42
## Silence after a failure, so that a wrong ending is not heard as a new beginning.
const _PAUSE := 0.7

## He was offered the Word and let it be.
var was_left := false

var _entry: WordEntry
var _rhythm: WordRhythm
var _voice: WordVoice
var _failures := 0
var _time := 0.0
var _pause_left := 0.0
var _patience := 0.0


## [param patience] is how long he may do nothing before it counts as a no; 0 waits for ever.
func run(rhythm: WordRhythm, voice: WordVoice, patience: float = 0.0) -> void:
	_patience = patience
	_rhythm = rhythm
	_voice = voice
	_restart()
	await _succeeded


func _physics_process(delta: float) -> void:
	_time += delta
	if _entry.is_over():
		_pause_left -= delta
		if _pause_left <= 0.0:
			_restart()
		return
	if _patience > 0.0 and _entry.state == WordEntry.State.WAITING and _time > _patience:
		was_left = true
		Events.word_entry_left.emit()
		_succeeded.emit()
		return
	_entry.check(_time)
	if _entry.state == WordEntry.State.FAILED:
		_fail()


func _unhandled_input(event: InputEvent) -> void:
	if _entry == null or _entry.is_over() or _voice.is_beating():
		return
	for action in _TAP_ACTIONS:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			_tap()
			return


func _tap() -> void:
	if not Balance.must_tap_word():
		_voice.beat_out(_rhythm)
		await _voice.finished
		_succeed()
		return
	var index := _entry.next_index()
	var on_beat := _entry.tap(_time)
	if on_beat:
		_voice.sound_beat(_rhythm.weights[index])
	Events.word_entry_tapped.emit(index, _entry.last_offset, on_beat)
	if _entry.state == WordEntry.State.DONE:
		_succeed()
	elif not on_beat:
		_fail()


func _restart() -> void:
	var window := minf(Balance.word_window() + _WIDER_PER_FAILURE * _failures, _WIDEST)
	_entry = WordEntry.new(_rhythm, window)
	_time = 0.0  # his patience begins anew with every try
	Events.word_entry_started.emit(_rhythm)


func _fail() -> void:
	_failures += 1
	_pause_left = _PAUSE
	Audio.sfx(&"aether_miss")
	Events.word_entry_finished.emit(false)


func _succeed() -> void:
	# A tap arrives before the physics of the same frame, which would begin another attempt.
	set_physics_process(false)
	set_process_unhandled_input(false)
	Events.word_entry_finished.emit(true)
	_succeeded.emit()
