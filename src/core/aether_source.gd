class_name AetherSource
extends Node3D
## Anything the Night-Hearing can perceive: a living thing, or a voice that calls.
##
## Without a rhythm it is only a presence, drawn as a soft pulse while the player listens. With
## one it can call, by itself or in answer to the Word.

signal called
## It heard the Word and is about to answer.
signal answering

const GROUP := &"aether_source"

## What it calls. Null for a creature that is merely alive.
@export var rhythm: WordRhythm
## Brightness of the soft pulse while listening. 0 for something that hides.
@export_range(0.0, 1.0) var presence := 1.0
## Metres at which the Word reaches it.
@export var hears_within := 400.0
## Answers the Word.
@export var answers := false
## Seconds between hearing the Word and answering. Someone far away should take longer.
@export var answer_delay := 1.4
## Seconds between calls of its own; 0 for none.
@export var calls_every := 0.0
## Set of lines spoken along with each call, if any.
@export var words: StringName = &""

var _voice := WordVoice.new()
var _until_call := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	_voice.source = self
	add_child(_voice)
	_until_call = calls_every
	Events.word_sent.connect(_on_word_sent)


func _physics_process(delta: float) -> void:
	if calls_every <= 0.0:
		return
	_until_call -= delta
	if _until_call <= 0.0:
		_until_call += calls_every
		send_call()


## Calls once. Without a rhythm nothing happens.
func send_call() -> void:
	if rhythm == null or not is_visible_in_tree():
		return
	Events.aether_call.emit(global_position, rhythm.kind, self)
	_voice.beat_out(rhythm)
	if words != &"":
		Speech.bark(words, self)
	called.emit()


func _on_word_sent(at: Vector3, true_word: bool, source: Node) -> void:
	if not (answers and true_word) or source == self:
		return
	if global_position.distance_to(at) > hears_within:
		return
	answering.emit()
	await get_tree().create_timer(answer_delay, false, true).timeout
	if is_inside_tree():
		send_call()
