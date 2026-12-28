class_name FireRest
extends Node3D
## Sitting down at a fire-hole: it saves, mends, and is where the story catches its breath.
##
## Place it where he sits, facing the fire (-Z). It brings its own checkpoint.

signal rested
## The story of this fire is told.
signal told

const _WALK_SPEED := 1.6
## Farther away than this he sits down where he is.
const _STEP := 3.0

@export var id: StringName = &""
@export var fire: FireHole
## The moment of the script that belongs to this fire, if any.
@export var beat: StringName = &""
## What is said afterwards, one set each time he sits.
@export var talks: Array[StringName] = [&"rest_alone"]

var chapter: StoryChapter

var _talk := 0

@onready var checkpoint: Checkpoint = %Checkpoint
@onready var spot: Interactable = %Spot


func _enter_tree() -> void:
	# Before the chapter looks for its checkpoints.
	(get_node(^"%Checkpoint") as Checkpoint).id = id


func _ready() -> void:
	spot.used.connect(_on_used)


func _on_used(_by: Node3D) -> void:
	var player := chapter.player
	if player.global_position.distance_to(global_position) < _STEP:
		await player.walk_to(global_position, _WALK_SPEED)
	player.rest()
	if fire != null:
		fire.flare()
	checkpoint.reach()
	rested.emit()
	await chapter.pause_for(1.6)
	if beat != &"" and not chapter.has_flag(StoryChapter.told(beat)):
		await chapter.tell_once(beat)
	elif _talk < talks.size():
		_talk += 1
		Speech.bark(talks[_talk - 1], player)
	told.emit()
