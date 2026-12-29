class_name NaaniAnimator
extends Node
## Shows what Naani does. Like the Wanderer's animator, it is told and never asked: everything
## works the same while there is only a stand-in.

const MODEL_PATH := "res://assets/models/naani/naani.glb"
const _POINT_TIME := 1.7
## Degrees from straight ahead within which an arm can point.
const _POINT_ANGLE := 100.0
const _STAND_IN_SIZE := Vector3(0.5, 1.7, 0.5)
const _STAND_IN_COLOUR := Color(0.72, 0.7, 0.66)

@export var naani: Naani
## Holds the visible body; turned half around, because models face +Z.
@export var model: Node3D

## Null while there is no model.
var skeleton: Skeleton3D

var _graph: NaaniAnimationGraph
var _clips: AnimationPlayer
var _look: HeadLook
var _face: Face
var _pointing: ArmReach
var _lean := BodyLean.new()
var _next: StringName = &""
var _next_in := 0.0
var _point_left := 0.0
var _point_at: Node3D


func _ready() -> void:
	_lean.setup(naani.gait)
	if not ResourceLoader.exists(MODEL_PATH):
		model.add_child(StandIn.build(_STAND_IN_SIZE, _STAND_IN_COLOUR))
		return
	var body: Node3D = (load(MODEL_PATH) as PackedScene).instantiate()
	model.add_child(body)
	_adopt_skeleton(body)


func _process(delta: float) -> void:
	if not naani.states.is_in(&"Carried"):
		_lean.update(naani.locomotion, naani.rotation.y, delta)
		model.basis = _lean.basis() * Basis(Vector3.UP, PI)
		model.position.y = naani.locomotion.step_offset
	if _graph == null:
		return
	if _next != &"":
		_next_in -= delta
		if _next_in <= 0.0:
			var after := _next
			_next = &""
			_graph.play(after, 0.0)
	_point(delta)
	_graph.update(delta)


## Walks, by speed and [param gait]: stand, crouch or hand.
func move(velocity: Vector3, gait: StringName) -> void:
	if _graph != null:
		_graph.set_motion(gait, velocity * naani.global_basis)


## Plays a full-body action over the gait, stretched to [param seconds] if given. A looping one
## stays until [method stop_action].
func play(action: StringName, seconds: float = 0.0) -> void:
	_next = &""
	if _graph != null:
		_graph.play(action, seconds)


## Plays one action and then another that stays.
func play_then(first: StringName, second: StringName) -> void:
	play(first)
	_next = second
	_next_in = maxf(length_of(first) - 0.15, 0.1)


func stop_action() -> void:
	_next = &""
	if _graph != null:
		_graph.stop()


## Seconds an action lasts: endless if it loops, a second if there is no such clip.
func length_of(action: StringName) -> float:
	if _clips == null or not _clips.has_animation(action):
		return 1.0
	var clip := _clips.get_animation(action)
	return INF if clip.loop_mode != Animation.LOOP_NONE else clip.length


func look_at(target: Node3D) -> void:
	if _look != null:
		_look.follow(target)
	if _face != null:
		_face.watch(target)


## Points at something for a moment, with the hand that he does not hold.
func point_at(target: Node3D) -> void:
	_point_at = target
	_point_left = _POINT_TIME
	if _graph != null and _pointing == null:
		_graph.begin_gesture()


## Whether her chest still rises when nothing else moves.
func breathe(on: bool) -> void:
	if _graph != null:
		_graph.set_pace(0.55 if on else 1.0)


func _point(delta: float) -> void:
	if _point_left <= 0.0:
		return
	_point_left -= delta
	if _point_left <= 0.0 or not is_instance_valid(_point_at):
		_point_left = 0.0
		_graph.set_upper(false)
		if _pointing != null:
			_pointing.let_go()
		return
	if _pointing == null:
		return
	var chest := naani.global_position + Vector3.UP * 1.35
	var way := (_point_at.global_position + Vector3.UP * 1.2 - chest).normalized()
	var flat := way * Vector3(1.0, 0.0, 1.0)
	if rad_to_deg((-naani.global_basis.z).angle_to(flat)) > _POINT_ANGLE:
		_pointing.let_go()
		return
	var left := -naani.global_basis.x
	_pointing.reach(chest + left * 0.18 + way * 0.62, left + Vector3.DOWN)


func _adopt_skeleton(body: Node3D) -> void:
	_clips = body.find_children("*", "AnimationPlayer", true, false)[0]
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_graph = NaaniAnimationGraph.new()
	body.add_child(_graph)
	_graph.setup(_clips, skeleton, naani.gait)
	if skeleton.find_bone("head") >= 0:
		_look = HeadLook.new()
		_look.bone_name = "head"
		skeleton.add_child(_look)
	_face = Face.attach(body)
	_pointing = ArmReach.attach(skeleton, "l")
