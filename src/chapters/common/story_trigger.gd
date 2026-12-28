class_name StoryTrigger
extends Area3D
## A place where something is said or begins. Give it a collision shape.
##
## It fires once, when the Wanderer is inside, [member needs] holds and, unless told otherwise,
## nothing hunts him: nobody listens to a story while running from a Hound.

signal fired

## The moment of the script to tell, if any.
@export var beat: StringName = &""
## Single lines to speak instead, when a moment is spread over a stretch of the way.
@export var lines: Array[StringName] = []
## A condition of the chapter that must hold first, see [method Chapter.holds].
@export var needs: StringName = &""
## A flag to set at once.
@export var sets: StringName = &""
@export var even_in_danger := false
@export var objective: StringName = &""
@export_group("Glance")
## He turns his head towards it, if anything.
@export var look_at_this: Node3D
@export var look_seconds := 4.0

var chapter: StoryChapter

var _is_inside := false
var _is_spent := false


func _ready() -> void:
	collision_layer = Layers.TRIGGER
	collision_mask = Layers.PLAYER
	body_entered.connect(func(_body: Node3D) -> void: _is_inside = true)
	body_exited.connect(func(_body: Node3D) -> void: _is_inside = false)


func _physics_process(_delta: float) -> void:
	if _is_inside and not _is_spent and _may_fire():
		_fire()


func _may_fire() -> bool:
	if chapter == null or chapter.player == null or chapter.player.is_locked():
		return false
	if needs != &"" and not chapter.holds(needs):
		return false
	return even_in_danger or not chapter.player.hunters.is_any()


func _fire() -> void:
	_is_spent = true
	set_physics_process(false)
	if sets != &"":
		chapter.set_flag(sets)
	if objective != &"":
		chapter.aim_for(objective)
	fired.emit()
	if look_at_this != null:
		_glance()
	if beat != &"":
		await chapter.tell_once(beat)
	else:
		await chapter.say_once(lines)


func _glance() -> void:
	chapter.player.head_look(look_at_this)
	await chapter.pause_for(look_seconds)
	chapter.player.head_look(null)
