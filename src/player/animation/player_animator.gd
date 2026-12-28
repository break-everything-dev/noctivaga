class_name PlayerAnimator
extends Node
## Shows what the body is doing. Play never waits for it: all timing comes from tuning, and
## animations are stretched to fit.

## A foot of the drawn body came down.
signal foot_planted(is_left: bool)

const _MODEL := preload("res://assets/models/wanderer/wanderer.glb")
const _HAND_BONE := "hand_r"
const _HEAD_BONE := "head"
## Metres between camera and head at which the body starts to fade and is gone.
const _FADE_FROM := 1.25
const _FADE_TO := 0.8

## Holds the visible body; turned 180 degrees, because models face +Z.
@export var model: Node3D
## Whatever is in the right hand.
@export var hand_socket: Node3D

var _graph := PlayerAnimationGraph.new()
var _clips: AnimationPlayer
var _look := HeadLook.new()
var _meshes: Array[GeometryInstance3D] = []
var _feet := FootPlants.new()
var _lean := BodyLean.new()
var _glow := ArmourGlow.new()

@onready var _player := owner as Player


func _ready() -> void:
	_lean.setup(_player.tuning)
	var body := _MODEL.instantiate() as Node3D
	model.add_child(body)
	_glow.setup(body)
	_adopt_skeleton(body)
	_meshes.assign(model.find_children("*", "GeometryInstance3D", true, false))


func _process(delta: float) -> void:
	_lean.update(_player.locomotion, _player.rotation.y, delta)
	_glow.update(_player.vigour.ratio(), delta)
	model.basis = _lean.basis() * Basis(Vector3.UP, PI)
	model.position.y = _player.locomotion.step_offset
	_graph.set_upper(_player.diskos.spinning and not _player.bond.is_carrying())
	_graph.update(delta)
	var foot := _feet.update(delta)
	if foot != FootPlants.Foot.NONE:
		foot_planted.emit(foot == FootPlants.Foot.LEFT)


## Walks, by speed and [param gait]: one of those in [PlayerAnimationGraph].
func move(velocity: Vector3, gait: StringName) -> void:
	_graph.set_motion(gait, velocity * _player.global_basis)


## Plays a full-body action over everything else, stretched to [param seconds] if given. A looping
## one stays until [method stop_action].
func play(action: StringName, seconds: float = 0.0) -> void:
	_graph.play(action, seconds)


func stop_action() -> void:
	_graph.stop()


## Lets the body fade when a wall pushes the camera into it.
func fade_near(distance: float) -> void:
	var transparency := smoothstep(_FADE_FROM, _FADE_TO, distance)
	for mesh in _meshes:
		mesh.transparency = transparency


## Seconds an animation lasts, or a second if there is no such animation.
func length_of(action: StringName) -> float:
	return _clips.get_animation(action).length if _clips.has_animation(action) else 1.0


func look_at(target: Node3D) -> void:
	_look.follow(target)


func _adopt_skeleton(body: Node3D) -> void:
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_clips = body.find_children("*", "AnimationPlayer", true, false)[0]
	body.add_child(_graph)
	_graph.setup(_clips, skeleton, _player.tuning)
	_feet.setup(skeleton)
	_look.bone_name = _HEAD_BONE
	skeleton.add_child(_look)
	var hand := BoneAttachment3D.new()
	hand.bone_name = _HAND_BONE
	skeleton.add_child(hand)
	hand_socket.reparent(hand, false)
	# The bone's +Y runs along whatever the hand holds, and so does the staff's.
	hand_socket.transform = Transform3D.IDENTITY
