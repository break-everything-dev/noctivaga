class_name PlayerAnimator
extends Node
## Shows what the body is doing. Play never waits for it: all timing comes from tuning, and
## animations are stretched to fit.
##
## While the model does not exist, a placeholder leans and turns in its stead and every call here
## quietly does nothing more.

## A foot of the drawn body came down.
signal foot_planted(is_left: bool)

const MODEL_PATH := "res://assets/models/wanderer/wanderer.glb"
const _PLACEHOLDER := preload("res://src/player/animation/placeholder.tscn")
const _HAND_BONE := "hand_r"
const _HEAD_BONE := "head"
## Metres between camera and head at which the body starts to fade and is gone.
const _FADE_FROM := 1.25
const _FADE_TO := 0.8

## Holds the visible body; turned 180 degrees, because models face +Z.
@export var model: Node3D
## Whatever is in the right hand.
@export var hand_socket: Node3D

var _graph: PlayerAnimationGraph
var _clips: AnimationPlayer
var _look: HeadLook
var _meshes: Array[GeometryInstance3D] = []
var _feet: FootPlants
var _lean := BodyLean.new()
var _glow := ArmourGlow.new()

@onready var _player := owner as Player


func _ready() -> void:
	_lean.setup(_player.tuning)
	var has_model := ResourceLoader.exists(MODEL_PATH)
	var body := (load(MODEL_PATH) as PackedScene if has_model else _PLACEHOLDER).instantiate()
	model.add_child(body)
	_glow.setup(body)
	_meshes.assign(model.find_children("*", "GeometryInstance3D", true, false))
	if has_model:
		_adopt_skeleton(body)


func _process(delta: float) -> void:
	_lean.update(_player.locomotion, _player.rotation.y, delta)
	_glow.update(_player.vigour.ratio(), delta)
	model.basis = _lean.basis() * Basis(Vector3.UP, PI)
	model.position.y = _player.locomotion.step_offset
	if _graph != null:
		_graph.set_upper(_player.diskos.spinning and not _player.bond.is_carrying())
		_graph.update(delta)
		_watch_feet(delta)


## True if steps can be told from the drawn body.
func has_feet() -> bool:
	return _feet != null


## Walks, by speed and [param gait]: one of those in [PlayerAnimationGraph].
func move(velocity: Vector3, gait: StringName) -> void:
	if _graph != null:
		_graph.set_motion(gait, velocity * _player.global_basis)


## Plays a full-body action over everything else, stretched to [param seconds] if given. A looping
## one stays until [method stop_action].
func play(action: StringName, seconds: float = 0.0) -> void:
	if _graph != null:
		_graph.play(action, seconds)


func stop_action() -> void:
	if _graph != null:
		_graph.stop()


## Lets the body fade when a wall pushes the camera into it.
func fade_near(distance: float) -> void:
	var transparency := smoothstep(_FADE_FROM, _FADE_TO, distance)
	for mesh in _meshes:
		mesh.transparency = transparency


## Seconds an animation lasts, or a second if there is no such animation.
func length_of(action: StringName) -> float:
	if _clips == null or not _clips.has_animation(action):
		return 1.0
	return _clips.get_animation(action).length


func look_at(target: Node3D) -> void:
	if _look != null:
		_look.follow(target)


func _watch_feet(delta: float) -> void:
	if _feet == null:
		return
	var foot := _feet.update(delta)
	if foot != FootPlants.Foot.NONE:
		foot_planted.emit(foot == FootPlants.Foot.LEFT)


func _adopt_skeleton(body: Node3D) -> void:
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var players := body.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_clips = players[0]
		_graph = PlayerAnimationGraph.new()
		body.add_child(_graph)
		_graph.setup(_clips, skeleton, _player.tuning)
		var feet := FootPlants.new()
		_feet = feet if feet.setup(skeleton) else null
	if skeleton.find_bone(_HAND_BONE) >= 0:
		var hand := BoneAttachment3D.new()
		hand.bone_name = _HAND_BONE
		skeleton.add_child(hand)
		hand_socket.reparent(hand, false)
		# The bone's +Y runs along whatever the hand holds, and so does the staff's.
		hand_socket.transform = Transform3D.IDENTITY
	if skeleton.find_bone(_HEAD_BONE) >= 0:
		_look = HeadLook.new()
		_look.bone_name = _HEAD_BONE
		skeleton.add_child(_look)
