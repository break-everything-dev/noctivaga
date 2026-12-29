class_name StoryMoment
extends StoryArea
## A [StoryArea] that waits for peace: nobody listens to a story while running from a Hound. It can
## also speak single lines, for a beat that is spread over a stretch of the way, and make him look.

const _NEAR := 45.0
const _WAITS_AT_MOST := 30.0

## Single lines to speak, in order, instead of a whole beat.
@export var lines: Array[StringName] = []
@export var even_in_danger := false
## He turns his head towards it, if anything.
@export var look_at_this: Node3D
@export var look_seconds := 4.0

var _patience := _WAITS_AT_MOST


func _physics_process(delta: float) -> void:
	if even_in_danger or _is_peaceful(delta):
		super(delta)


## Only what is near counts, and not for ever: something that hunts him from a place where it cannot
## reach him must not hold up the story, let alone the whole journey.
func _is_peaceful(delta: float) -> bool:
	var player := _chapter.player
	if player == null or player.hunters.near(player.global_position, _NEAR).is_empty():
		_patience = _WAITS_AT_MOST
		return true
	if player.global_position.distance_to(global_position) < _NEAR:
		_patience -= delta
	return _patience <= 0.0


func _happen() -> void:
	super()
	if look_at_this != null:
		_glance()
	for line in lines:
		await _chapter.say_once(line)


func _glance() -> void:
	_chapter.player.head_look(look_at_this)
	await _chapter.pause_for(look_seconds)
	_chapter.player.head_look(null)
