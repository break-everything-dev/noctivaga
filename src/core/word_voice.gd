class_name WordVoice
extends Node3D
## Beats out a rhythm in the aether, one ring and one sound for each beat.
##
## The Wanderer, Naani, false callers and the Millions all use this one voice, so the Word always
## looks and sounds the same whoever sends it.

## [param completed] is false if it was broken off.
signal finished(completed: bool)

## Named as the sender in every event. Defaults to the parent.
@export var source: Node3D

var _rhythm: WordRhythm
var _time := 0.0


func _ready() -> void:
	if source == null:
		source = get_parent() as Node3D
	set_physics_process(false)


func is_beating() -> bool:
	return is_physics_processing()


## Starts the figure from the beginning. A mute call has no beats and is over at once.
func beat_out(rhythm: WordRhythm) -> void:
	_rhythm = rhythm
	# A hair before zero, so that a first beat at 0.0 is still ahead.
	_time = -0.001
	set_physics_process(true)


func break_off() -> void:
	if is_beating():
		set_physics_process(false)
		finished.emit(false)


func _physics_process(delta: float) -> void:
	var before := _time
	_time += delta
	for index in _rhythm.beats_between(before, _time):
		sound_beat(_rhythm.weights[index])
	if _time >= _rhythm.span():
		set_physics_process(false)
		finished.emit(true)


## One beat, also used when the player taps the Word himself.
func sound_beat(weight: float) -> void:
	Audio.sfx(&"aether_heavy" if weight > 0.7 else &"aether_light", global_position)
	Events.aether_beat.emit(global_position, weight, source)
