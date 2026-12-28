class_name WordEntry
extends RefCounted
## Judges a player tapping a rhythm, beat by beat. Pure arithmetic: no input, no sound, no clock
## of its own, so every rule can be tested.
##
## Time starts with the first tap. The gap to the second beat sets the player's own tempo within
## reason, because what matters is the figure and not the metronome.

enum State { WAITING, TAPPING, DONE, FAILED }

## The player's tempo may differ this much from the written one.
const TEMPO_FREEDOM := 0.18

var rhythm: WordRhythm
var state := State.WAITING
## Seconds the last tap was late (+) or early (-).
var last_offset := 0.0

var _window := 0.0
var _start := 0.0
var _next := 0
var _tempo := 1.0


func _init(new_rhythm: WordRhythm, window: float) -> void:
	rhythm = new_rhythm
	_window = window


## Takes a tap at [param time] seconds. Returns true if it was on the beat.
func tap(time: float) -> bool:
	if is_over():
		return false
	if state == State.WAITING:
		_start = time
		state = State.TAPPING
	last_offset = time - _due()
	if absf(last_offset) > _tolerance():
		state = State.FAILED
		return false
	if _next == 1:
		_adopt_tempo(time - _start)
	_next += 1
	if _next == rhythm.beats.size():
		state = State.DONE
	return true


## Fails the attempt if the next beat is overdue at [param time].
func check(time: float) -> void:
	if state == State.TAPPING and time > _due() + _tolerance():
		state = State.FAILED


## Index of the beat that is expected next.
func next_index() -> int:
	return _next


func is_over() -> bool:
	return state == State.DONE or state == State.FAILED


func _due() -> float:
	return _start + rhythm.beats[_next] * _tempo


func _tolerance() -> float:
	return tolerance(rhythm, _next, _window)


## Seconds that a tap may be off the beat with this number. The second beat sets the tempo, so it
## has at least the freedom of the tempo.
static func tolerance(judged: WordRhythm, index: int, window: float) -> float:
	return maxf(window, judged.beats[1] * TEMPO_FREEDOM) if index == 1 else window


func _adopt_tempo(gap: float) -> void:
	var written := rhythm.beats[1]
	_tempo = clampf(gap / written, 1.0 - TEMPO_FREEDOM, 1.0 + TEMPO_FREEDOM)
