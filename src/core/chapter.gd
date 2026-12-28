class_name Chapter
extends Node3D
## Root of every chapter scene: owns the player, the checkpoints and what the chapter remembers.
##
## A chapter overrides [method begin] for its opening and [method _checkpoint] to rebuild itself.
## A retry loads a fresh copy of the scene and calls [method begin] with the last checkpoint, so
## nothing has to be undone by hand.

signal finished

const PLAYER := preload("res://src/player/player.tscn")

@export var chapter_id: StringName = &""
@export var auto_path: AutoPath
## Light that is everywhere in this chapter, see [member LightField.ambient].
@export_range(0.0, 1.0) var ambient_exposure := 0.0

var player: Player
## What the chapter remembers across retries and sessions. Saved at each checkpoint, so it holds
## only what JSON can: numbers, text, booleans, lists and dictionaries.
var state: Dictionary = {}

var _checkpoints: Dictionary[StringName, Checkpoint] = {}


func _enter_tree() -> void:
	# A chapter started on its own from the editor still needs the game around it.
	Game.adopt.call_deferred(self)


## Places the player, applies the checkpoint and starts the chapter. Overrides call
## [code]super(checkpoint)[/code] first. An empty id means the beginning.
func begin(checkpoint: StringName) -> void:
	LightField.ambient = ambient_exposure
	LightField.clear_cache()
	_find_checkpoints()
	var start := _start_for(checkpoint)
	player = PLAYER.instantiate()
	add_child(player)
	if start != null:
		player.place_at(start.global_transform)
		_mark_passed(start)
	_checkpoint(start.id if start != null else &"")


## Puts the chapter in the state it has at this checkpoint: which doors are open, who is gone, what
## plays. Called once after [method begin] has placed the player. Use [member state] for the rest.
func _checkpoint(_id: StringName) -> void:
	pass


## Ends the chapter; the next one follows.
func finish() -> void:
	finished.emit()
	Game.finish_chapter()


## Starts a cutscene. See [Sequence].
func sequence(skippable: bool = true, bars: bool = true) -> Sequence:
	var seq := Sequence.new()
	add_child(seq)
	seq.begin(player, skippable, bars)
	return seq


## Remembers something. The autopilot can wait for it, see [constant AutoPoint.WAIT_FLAG].
func set_flag(flag: StringName, value: Variant = true) -> void:
	state[String(flag)] = value


func has_flag(flag: StringName) -> bool:
	return bool(state.get(String(flag), false))


func checkpoint_ids() -> Array[StringName]:
	return _checkpoints.keys()


func _find_checkpoints() -> void:
	for node in find_children("*", "Checkpoint", true, false):
		var checkpoint := node as Checkpoint
		if checkpoint.id == &"":
			push_error("%s has a checkpoint without an id: %s" % [chapter_id, checkpoint.name])
			continue
		_checkpoints[checkpoint.id] = checkpoint
		checkpoint.reached.connect(_on_checkpoint_reached)


func _start_for(id: StringName) -> Checkpoint:
	if _checkpoints.has(id):
		return _checkpoints[id]
	if id != &"":
		push_error("%s has no checkpoint %s" % [chapter_id, id])
	return _checkpoints.values()[0] if not _checkpoints.is_empty() else null


## Everything up to where we start counts as reached, so walking back cannot undo progress.
func _mark_passed(start: Checkpoint) -> void:
	for checkpoint: Checkpoint in _checkpoints.values():
		checkpoint.is_reached = true
		if checkpoint == start:
			return


func _on_checkpoint_reached(checkpoint: Checkpoint) -> void:
	SaveGame.write(checkpoint.id, chapter_id, state)
	Events.checkpoint_reached.emit(checkpoint.id)
