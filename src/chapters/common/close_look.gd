class_name CloseLook
extends Interactable
## Something small that deserves to be looked at: the picture goes up to it, and he says what there
## is to say. Give it a collision shape to stand in and a camera.

@export var view: Camera3D
## The moment of the script that belongs to it, if any.
@export var beat: StringName = &""
## What this is for the Records, if anything. See [signal Events.thing_found].
@export var found: StringName = &""
## A light that is only there while he looks, so that it can be seen in any dark.
@export var glow: Light3D
@export var approach := 1.1
## Intensity of the music while he looks, or below 0 to leave it alone.
@export_range(-1.0, 1.0) var intensity := -1.0
## Seconds without words, before and after them.
@export var pause := 0.8

var _glow_energy := 0.0

@onready var _chapter := owner as StagedChapter


func _ready() -> void:
	super()
	used.connect(_look)
	if glow != null:
		_glow_energy = glow.light_energy
		glow.light_energy = 0.0


func _look(_by: Node3D) -> void:
	var seq := _chapter.sequence()
	_light_up(_glow_energy, approach)
	if intensity >= 0.0:
		Audio.intensity(intensity)
	await seq.shot(view, approach + pause, approach)
	if found != &"":
		Events.thing_found.emit(found)
	if beat != &"" and not _chapter.has_told(beat):
		await _chapter.tell_in(seq, beat)
	await seq.wait(pause)
	_light_up(0.0, 0.5)
	if intensity >= 0.0:
		Audio.intensity(0.0)
	await seq.finish()


func _light_up(energy: float, seconds: float) -> void:
	if glow != null:
		create_tween().tween_property(glow, "light_energy", energy, seconds)
