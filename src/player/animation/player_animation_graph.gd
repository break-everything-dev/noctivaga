class_name PlayerAnimationGraph
extends AnimationTree
## The blend tree of the Wanderer, built from the animation names in docs/ASSETS.md.
##
## [codeblock]
## gait (stand, aim, winded, stumble, crouch, listen, hand, carry) -> upper body (spin) -> action
## [/codeblock]
##
## It is built in code because the clips come from a pipeline: a missing clip falls back to a
## similar one instead of breaking a saved scene.

const _GAIT_BLEND := 0.22
## Seconds the legs lag behind the speed. Without it a sharp turn or stop, where the speed passes
## through zero, flashes the standing pose for a frame or two.
const _LEG_LAG := 0.075
## Setting off is answered faster than stopping.
const _LEG_LAG_STARTING := 0.04
## The only gait in which he walks sideways and backwards.
const _STRAFING := &"aim"
const _ACTION_IN := 0.09
const _ACTION_OUT := 0.2
const _SLOTS: Array[StringName] = [&"slot_a", &"slot_b"]
## What to show while a clip has not been made.
const _FALLBACKS: Dictionary[StringName, StringName] = {
	&"idle_breath": &"idle",
	&"stumble_run": &"jog",
	&"crouch_idle": &"idle",
	&"crouch_walk": &"walk",
	&"listen": &"idle",
	&"listen_walk": &"walk",
	&"hand_idle": &"idle",
	&"hand_walk": &"walk",
	&"carry_idle": &"idle",
	&"carry_walk": &"walk",
	&"carry_strike": &"strike_1",
	&"sprint": &"jog",
	&"jog": &"walk",
	&"walk_back": &"walk",
	&"strafe_left": &"walk",
	&"strafe_right": &"walk",
}

var _clips: AnimationPlayer
var _gait: StringName = &"stand"
var _motion := Vector2.ZERO
var _wanted_motion := Vector2.ZERO
var _tuning: PlayerTuning
var _slot := 0
var _action_target := 0.0
var _action_weight := 0.0
var _action_left := INF
var _upper_target := 0.0
var _upper_weight := 0.0


func setup(clips: AnimationPlayer, skeleton: Skeleton3D, tuning: PlayerTuning) -> void:
	_clips = clips
	_tuning = tuning
	var tree := AnimationNodeBlendTree.new()
	_add_gaits(tree)
	_add_upper_body(tree, skeleton)
	_add_actions(tree)
	tree.connect_node(&"output", 0, &"action")
	tree_root = tree
	anim_player = get_path_to(clips)
	callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	active = true


func update(delta: float) -> void:
	var is_starting := _wanted_motion.length() > _motion.length()
	var lag := _LEG_LAG_STARTING if is_starting else _LEG_LAG
	_motion = _motion.lerp(_wanted_motion, 1.0 - exp(-delta / lag))
	_move_legs()
	_action_left -= delta
	# Fading out starts early enough to be over when the action is.
	if _action_left <= _ACTION_OUT * 0.5:
		_action_target = 0.0
	var time := _ACTION_IN if _action_target > _action_weight else _ACTION_OUT
	_action_weight = move_toward(_action_weight, _action_target, delta / time)
	_upper_weight = move_toward(_upper_weight, _upper_target, delta / _ACTION_OUT)
	set(&"parameters/action/blend_amount", smoothstep(0.0, 1.0, _action_weight))
	set(&"parameters/upper/blend_amount", smoothstep(0.0, 1.0, _upper_weight))


## [param local] is the velocity as the body sees it: -Z is forward.
func set_motion(gait: StringName, local: Vector3) -> void:
	if _gait != gait:
		_gait = gait
		set(&"parameters/gait/transition_request", gait)
	_wanted_motion = Vector2(local.x, -local.z)


func play(action: StringName, seconds: float) -> void:
	var clip := _resolve(action)
	if clip == &"":
		return
	_slot = 1 - _slot
	var slot := _SLOTS[_slot]
	var length := _clips.get_animation(clip).length
	var is_looping := _clips.get_animation(clip).loop_mode != Animation.LOOP_NONE
	(_node(slot) as AnimationNodeAnimation).animation = clip
	var pace := length / seconds if seconds > 0.0 and not is_looping else 1.0
	set(StringName("parameters/%s_pace/scale" % slot), pace)
	set(StringName("parameters/%s_seek/seek_request" % slot), 0.0)
	set(&"parameters/slot/transition_request", slot)
	_action_target = 1.0
	_action_left = INF if is_looping else length / pace


func stop() -> void:
	_action_target = 0.0


func set_upper(on: bool) -> void:
	_upper_target = 1.0 if on else 0.0


func _move_legs() -> void:
	var path := StringName("parameters/%s/blend_position" % _gait)
	if _gait == _STRAFING:
		set(path, _motion)
	else:
		set(path, _motion.length())


# --- Building ---


func _add_gaits(tree: AnimationNodeBlendTree) -> void:
	var gaits: Array[StringName] = [
		&"stand", &"aim", &"winded", &"stumble", &"crouch", &"listen", &"hand", &"carry"
	]
	var chooser := AnimationNodeTransition.new()
	chooser.xfade_time = _GAIT_BLEND
	chooser.input_count = gaits.size()
	tree.add_node(&"gait", chooser)
	tree.add_node(&"stand", _running_line())
	tree.add_node(&"aim", _strafing_space())
	tree.add_node(&"winded", _line(&"idle_breath", &"walk", _tuning.walk_speed))
	tree.add_node(&"stumble", _line(&"idle_breath", &"stumble_run", _tuning.walk_speed))
	tree.add_node(&"crouch", _line(&"crouch_idle", &"crouch_walk", _tuning.crouch_speed))
	tree.add_node(&"listen", _line(&"listen", &"listen_walk", _tuning.listen_speed))
	tree.add_node(&"hand", _line(&"hand_idle", &"hand_walk", _tuning.walk_speed))
	tree.add_node(&"carry", _line(&"carry_idle", &"carry_walk", _tuning.carry_speed))
	for index in gaits.size():
		chooser.set_input_name(index, gaits[index])
		tree.connect_node(&"gait", index, gaits[index])


func _running_line() -> AnimationNodeBlendSpace1D:
	var space := _line(&"idle", &"walk", _tuning.walk_speed)
	space.max_space = _tuning.sprint_speed
	space.add_blend_point(_clip_node(&"jog"), _tuning.jog_speed, -1, &"jog")
	space.add_blend_point(_clip_node(&"sprint"), _tuning.sprint_speed, -1, &"sprint")
	return space


func _strafing_space() -> AnimationNodeBlendSpace2D:
	var space := AnimationNodeBlendSpace2D.new()
	var top := _tuning.walk_speed
	space.min_space = Vector2(-top, -top)
	space.max_space = Vector2(top, top)
	space.sync_mode = AnimationNodeBlendSpace2D.SYNC_MODE_CYCLIC_MUTABLE
	var directions: Dictionary[StringName, Vector2] = {
		&"idle": Vector2.ZERO,
		&"walk": Vector2.DOWN,
		&"walk_back": Vector2.UP,
		&"strafe_left": Vector2.LEFT,
		&"strafe_right": Vector2.RIGHT,
	}
	for clip in directions:
		space.add_blend_point(_clip_node(clip), directions[clip] * top, -1, clip)
	return space


func _line(still: StringName, moving: StringName, speed: float) -> AnimationNodeBlendSpace1D:
	var space := AnimationNodeBlendSpace1D.new()
	space.min_space = 0.0
	space.max_space = speed
	space.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_MUTABLE
	space.add_blend_point(_clip_node(still), 0.0, -1, &"still")
	space.add_blend_point(_clip_node(moving), speed, -1, &"moving")
	return space


func _add_upper_body(tree: AnimationNodeBlendTree, skeleton: Skeleton3D) -> void:
	var upper := AnimationNodeBlend2.new()
	upper.filter_enabled = true
	var root := skeleton.find_bone("spine_top")
	for bone in skeleton.get_bone_count():
		if root >= 0 and _is_below(skeleton, bone, root):
			for path in _tracks_of(skeleton.get_bone_name(bone)):
				upper.set_filter_path(path, true)
	tree.add_node(&"upper", upper)
	tree.add_node(&"spin", _clip_node(&"spin_hold"))
	tree.connect_node(&"upper", 0, &"gait")
	tree.connect_node(&"upper", 1, &"spin")


func _add_actions(tree: AnimationNodeBlendTree) -> void:
	var chooser := AnimationNodeTransition.new()
	chooser.xfade_time = _ACTION_IN
	chooser.input_count = _SLOTS.size()
	tree.add_node(&"slot", chooser)
	for index in _SLOTS.size():
		var slot := _SLOTS[index]
		chooser.set_input_name(index, slot)
		tree.add_node(slot, _clip_node(&"idle"))
		tree.add_node("%s_seek" % slot, AnimationNodeTimeSeek.new())
		tree.add_node("%s_pace" % slot, AnimationNodeTimeScale.new())
		tree.connect_node("%s_seek" % slot, 0, slot)
		tree.connect_node("%s_pace" % slot, 0, "%s_seek" % slot)
		tree.connect_node(&"slot", index, "%s_pace" % slot)
	tree.add_node(&"action", AnimationNodeBlend2.new())
	tree.connect_node(&"action", 0, &"upper")
	tree.connect_node(&"action", 1, &"slot")


func _clip_node(clip: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = _resolve(clip)
	return node


## The clip itself, a similar one, or nothing.
func _resolve(clip: StringName) -> StringName:
	while not _clips.has_animation(clip):
		if not _FALLBACKS.has(clip):
			return &""
		clip = _FALLBACKS[clip]
	return clip


func _node(node_name: StringName) -> AnimationNode:
	return (tree_root as AnimationNodeBlendTree).get_node(node_name)


## Paths of the tracks that move a bone, as they are written in the clips.
func _tracks_of(bone: String) -> Array[NodePath]:
	var paths: Array[NodePath] = []
	var clip := _clips.get_animation(_resolve(&"idle"))
	for track in clip.get_track_count():
		var path := clip.track_get_path(track)
		if path.get_concatenated_subnames() == bone:
			paths.append(path)
	return paths


func _is_below(skeleton: Skeleton3D, bone: int, root: int) -> bool:
	while bone >= 0:
		if bone == root:
			return true
		bone = skeleton.get_bone_parent(bone)
	return false
