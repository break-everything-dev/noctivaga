class_name StoryArea
extends Area3D
## Something happens when the Wanderer comes here: a beat is told, a hint is shown, a goal is
## named, a flag is set. Everything is optional, and all of it happens once.

## Sent on the first entry only, before anything is told.
signal reached

@export var beat: StringName = &""
## Text id of a hint to show, see [method StoryChapter.teach].
@export var hint: StringName = &""
## Text id of the new goal.
@export var objective: StringName = &""
## Flag of the chapter that must be set before this place does anything.
@export var only_after: StringName = &""
## Flag of the chapter that this place sets.
@export var sets_flag: StringName = &""
## Seconds between entering and the first word.
@export var delay := 0.0
## Metres across, up and deep. Used if there is no collision shape beneath this node.
@export var size := Vector3(14.0, 12.0, 4.0)

var _is_spent := false

@onready var _chapter := owner as StoryChapter


func _ready() -> void:
	collision_layer = Layers.TRIGGER
	collision_mask = Layers.PLAYER
	if find_children("*", "CollisionShape3D").is_empty():
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		add_child(shape)


## Returns when he has been here, at once if that is already so.
func until_reached() -> void:
	if not _is_spent:
		await reached


## Asked every tick, because the player may already be inside when [member only_after] is set.
func _physics_process(_delta: float) -> void:
	if _is_spent or not has_overlapping_bodies() or _chapter.player.is_locked():
		return
	if only_after != &"" and not _chapter.has_flag(only_after):
		return
	_is_spent = true
	_happen()


func _happen() -> void:
	reached.emit()
	if sets_flag != &"":
		_chapter.set_flag(sets_flag)
	if objective != &"":
		_chapter.aim_for(objective)
	if delay > 0.0:
		await _chapter.pause_for(delay)
	if hint != &"":
		_chapter.teach(hint)
	if beat != &"":
		_chapter.tell_once(beat)
