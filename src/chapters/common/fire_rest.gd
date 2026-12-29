class_name FireRest
extends Node3D
## A fire-hole of the region as a place to rest: seat, checkpoint and story in one.
##
## Turn it so that -Z points the way the journey goes on. He sits with his back to where he came
## from, looks over the fire at what is next, and after a retry he stands there facing it.

## He has sat down. [param is_first] is false when he comes back to it.
signal rested(is_first: bool)

const _SEAT_DISTANCE := 2.7
const _WALK := 1.7
## Seconds between the last word of the story and his own thoughts.
const _SILENCE := 21.0
const _MORE_SILENCE := 16.0

## Id of the fire-hole in the region's layout. This node moves there by itself.
@export var fire: StringName = &""
@export var checkpoint_id: StringName = &""
## Told while he sits, in order, the first time only.
@export var beats: Array[StringName] = []
## Single lines spoken after them, also only once.
@export var last_words: Array[StringName] = []
## What he says when there is no story left: a set of barks.
@export var thoughts: StringName = &"rest_alone"
@export var objective: StringName = &""

var checkpoint := Checkpoint.new()
var hole: FireHole

var _seat := Marker3D.new()
var _approach := Marker3D.new()
var _spot := Interactable.new()
var _visits := 0

@onready var _chapter := owner as StoryChapter


func _enter_tree() -> void:
	var region := Region.at(get_tree(), global_position)
	hole = region.get_node_or_null("Fires/%s" % fire) as FireHole if region != null else null
	if hole == null:
		push_error("No fire-hole called %s" % fire)
		return
	global_position = hole.global_position
	_put(_seat, _SEAT_DISTANCE, region)
	_put(_approach, _SEAT_DISTANCE + 1.0, region)
	checkpoint.name = "Checkpoint"
	checkpoint.id = checkpoint_id
	_put(checkpoint, _SEAT_DISTANCE, region)


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = 3.9
	disc.height = 4.0
	shape.shape = disc
	_spot.add_child(shape)
	_spot.prompt_id = &"prompt.rest"
	_spot.used.connect(_on_used)
	add_child(_spot)


func _put(node: Node3D, distance: float, region: Region) -> void:
	add_child(node)
	node.position = Vector3(0.0, 0.0, distance)
	node.global_position.y = region.height_at(node.global_position)


func _on_used(_by: Node3D) -> void:
	_visits += 1
	var visit := _visits
	var player := _chapter.player
	_spot.enabled = false
	player.lock(&"rest", true)
	await player.walk_to(_approach.global_position, _WALK)
	await player.walk_to(_seat.global_position, _WALK)
	player.rest()
	hole.flare()
	player.unlock(&"rest")
	var is_first := not checkpoint.is_reached
	checkpoint.reach()
	Audio.music(&"rest", 3.0)
	if objective != &"":
		_chapter.aim_for(objective)
	rested.emit(is_first)
	_tell(visit)
	await _chapter.pause_for(3.0)
	_spot.enabled = true
	while _is_seated():
		await _chapter.pause_for(0.3)
	if visit == _visits:
		_chapter.resume_music()


func _tell(visit: int) -> void:
	await _chapter.pause_for(1.6)
	for beat in beats:
		await _chapter.tell_once(beat)
	for line in last_words:
		await _chapter.say_once(line)
	for silence: float in [_SILENCE, _MORE_SILENCE]:
		await _chapter.pause_for(silence)
		if visit != _visits or not _is_seated():
			return
		Speech.bark(thoughts, _chapter.player)


func _is_seated() -> bool:
	return is_inside_tree() and _chapter.player.states.is_in(&"Rest")
