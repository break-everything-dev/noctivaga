class_name Episode
extends Node3D
## One encounter or scene of a chapter, with its cast, its places and its own small script.
##
## A chapter is a string of these. Each sleeps until the Wanderer comes near its [member heart],
## so that nothing far away thinks, sounds or spoils its entrance, and is left out altogether
## when the journey is taken up again beyond it.

signal woken

const _INTERVAL := 0.25

## Checkpoint at which this begins. Only needed where a chapter is a chain of scenes.
@export var begins_at: StringName = &""
## Checkpoint from which on this is past. Empty: it is always there.
@export var over_from: StringName = &""
## Holds the creatures and whatever else exists only while this is awake. Optional.
@export var cast: Node3D
## The middle of it. Optional: without one it wakes at once.
@export var heart: Node3D
@export var wakes_within := 110.0

var chapter: StoryChapter
var is_awake := false

var _until_look := 0.0


## Called by the chapter once the Wanderer is on stage.
func prepare(host: StoryChapter) -> void:
	chapter = host
	_set_cast(false)
	_prepare()


func _physics_process(delta: float) -> void:
	if is_awake or chapter == null:
		return
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = _INTERVAL
		if heart == null or _distance() < wakes_within:
			wake()


func wake() -> void:
	if not is_awake:
		is_awake = true
		_set_cast(true)
		_wake()
		woken.emit()


## Overridden: connect what has to be ready from the start.
func _prepare() -> void:
	pass


## Overridden: the cast has just come to life.
func _wake() -> void:
	pass


func _distance() -> float:
	return heart.global_position.distance_to(chapter.player.global_position)


func _set_cast(on: bool) -> void:
	if cast != null:
		cast.visible = on
		cast.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
