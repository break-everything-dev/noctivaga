class_name StoryMoment
extends StoryArea
## A [StoryArea] that waits for peace: nobody listens to a story while running from a Hound. It can
## also speak single lines, for a beat that is spread over a stretch of the way, and make him look.

## Single lines to speak, in order, instead of a whole beat.
@export var lines: Array[StringName] = []
@export var even_in_danger := false
## He turns his head towards it, if anything.
@export var look_at_this: Node3D
@export var look_seconds := 4.0


func _physics_process(delta: float) -> void:
	if even_in_danger or not _chapter.player.hunters.is_any():
		super(delta)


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
