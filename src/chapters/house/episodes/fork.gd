class_name Fork
extends Episode
## A fork in the night. From the easy way up to the right a kind voice calls; from the dark lane
## on the left, much fainter, comes the Word.
##
## The false voice always speaks first and is always louder. The player can test them both: whoever
## sends the Word is answered by each in its own rhythm, and only one of them has the light beat.

## He took the wrong way far enough to count.
signal followed
## He turned from the false voice, or put it to the test.
signal refused

const _FIGURE := 4.2
const _CALL_AGAIN := 15.0
## The rock stands open towards the House at every fork, and it is nearer each time. How far above
## its door he looks, and for how long.
const _LOOKS_UP := 32.0
const _LOOKS_FOR := 3.0

@export var place: StoryArea
## The false voice's line, and what he thinks of it.
@export var call_line: StringName = &""
@export var thought_line: StringName = &""
@export var false_voice: AetherSource
@export var true_voice: AetherSource
@export var wrong_way: StoryArea
@export var right_way: StoryArea
@export var caption_id: StringName = &"caption.word_mute"

var is_decided := false

var _has_called := false
var _until_call := _CALL_AGAIN
var _is_true_next := true


func _prepare() -> void:
	place.reached.connect(_on_place_reached)
	wrong_way.reached.connect(_on_wrong_way_reached)
	right_way.reached.connect(_on_right_way_reached)
	Events.word_sent.connect(_on_word_sent)


func _physics_process(delta: float) -> void:
	super(delta)
	if not _has_called or is_decided:
		return
	# Both keep calling, turn about, until he has made up his mind.
	_until_call -= delta
	if _until_call <= 0.0 and not Speech.is_speaking():
		_until_call = _CALL_AGAIN * 0.5
		if _is_true_next:
			true_voice.send_call()
			Speech.caption(&"caption.word_faint", true_voice)
		else:
			false_voice.send_call()
			Speech.caption(caption_id, false_voice)
		_is_true_next = not _is_true_next


func _on_place_reached() -> void:
	chapter.voices[&"false_voice"] = false_voice
	var house := chapter.region.get_node(^"SetPieces/house_of_silence") as Node3D
	chapter.behold(house.global_position + Vector3.UP * _LOOKS_UP, _LOOKS_FOR, 1.4)
	await chapter.say_once(call_line)
	false_voice.send_call()
	Speech.caption(caption_id, false_voice)
	await chapter.pause_for(_FIGURE)
	await chapter.say_once(thought_line)
	_has_called = true
	_until_call = 2.0
	_told()


## Overridden: the voices have been introduced.
func _told() -> void:
	pass


func _on_wrong_way_reached() -> void:
	if not is_decided:
		followed.emit()


func _on_right_way_reached() -> void:
	if not is_decided:
		is_decided = true
		refused.emit()


func _on_word_sent(_at: Vector3, true_word: bool, source: Node) -> void:
	if true_word and source is Player and _has_called and _distance() < wakes_within:
		_until_call = _CALL_AGAIN
		_tested()


## Overridden: he has asked them for the Word.
func _tested() -> void:
	pass
