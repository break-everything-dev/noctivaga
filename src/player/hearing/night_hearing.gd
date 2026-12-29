class_name NightHearing
extends Node3D
## The Wanderer's gift: hearing the aether, and speaking the Word into it.

## The Word was sent, or an attempt at it failed.
signal word_finished(success: bool)

## Help for [method offer_word]: nothing on the screen says that the Word is wanted.
const UNASKED := -1

## The Master-Word.
@export var word: WordRhythm
@export var voice: WordVoice
## Seconds to sink into listening. The mix, the light and the camera follow the same pace.
@export var sink_time := 0.45
## Seconds between two pulses that show the way.
@export var guide_cooldown := 2.0

## From 0 (the ordinary world) to 1 (all aether), for effects that follow it.
var depth := 0.0

var _is_active := false
var _guide_ready_in := 0.0
var _entry: WordTapping

@onready var _player := owner as Player


func _ready() -> void:
	voice.source = _player
	voice.finished.connect(_on_voice_finished)


func _physics_process(delta: float) -> void:
	depth = move_toward(depth, 1.0 if _is_active else 0.0, delta / sink_time)
	_guide_ready_in -= delta


func is_active() -> bool:
	return _is_active


## While he is asked for the Word he goes on listening, whatever the button does.
func set_active(on: bool) -> void:
	if on == _is_active or (_entry != null and not on):
		return
	_is_active = on
	if not on:
		voice.break_off()
	Audio.listening(on)
	Events.listening_changed.emit(on)


## He beats out the Word by himself. Leaving the listening stance breaks it off.
func call_word() -> void:
	if voice.is_beating():
		return
	_player.animator.play(&"call", word.span() + 0.4)
	Events.aether_call.emit(global_position, word.kind, _player)
	voice.beat_out(word)


## Asks the player to beat the Word himself and returns when it has been sent. Those who turned
## tapping off send it with one press.
## [param help] is how much of the figure he sees, see [signal Events.word_help_changed].
func request_word(help: int = 3) -> void:
	await offer_word(0.0, help)


## Like [method request_word], but he may leave it: returns false if he has not begun within
## [param patience] seconds.
func offer_word(patience: float, help: int = 3) -> bool:
	Events.word_help_changed.emit(help)
	_entry = WordTapping.new()
	add_child(_entry)
	_player.lock(&"word", true)
	set_active(true)
	await _entry.run(word, voice, patience)
	var is_sent := not _entry.was_left
	_entry.queue_free()
	_entry = null
	set_active(false)
	_player.unlock(&"word")
	Events.word_help_changed.emit(3)
	if is_sent:
		_send()
	return is_sent


## Shows the way for a moment.
func pulse_guide() -> void:
	if _guide_ready_in > 0.0:
		return
	_guide_ready_in = guide_cooldown
	var path := get_tree().get_first_node_in_group(AutoPath.GROUP) as AutoPath
	if path != null:
		var direction := path.direction_from(_player.global_position)
		Events.guide_pulsed.emit(_player.global_position, direction)


func _on_voice_finished(completed: bool) -> void:
	if _entry != null:
		return  # request_word() decides when the Word is out
	if completed:
		_send()
	else:
		word_finished.emit(false)


func _send() -> void:
	Events.word_sent.emit(global_position, true, _player)
	word_finished.emit(true)
