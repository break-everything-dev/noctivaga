class_name NaaniAnimationGraph
extends PlayerAnimationGraph
## The Wanderer's blend tree with Naani's clips in it: she runs instead of sprinting, and her
## upper body points at things instead of holding a Diskos.

const _HERS: Dictionary[StringName, StringName] = {
	&"sprint": &"run",
	&"listen_walk": &"walk",
	&"lie": &"collapse",
	&"carried": &"lie",
	&"cower": &"crouch_idle",
	&"startle": &"idle",
	&"stand_up": &"idle",
	&"throw": &"idle",
	&"sit": &"idle",
}

const _GESTURE := &"spin"


## Starts the pointing gesture from its beginning.
func begin_gesture() -> void:
	set(&"parameters/gesture_seek/seek_request", 0.0)
	set_upper(true)


## Speed of the current action, for breath that is almost gone.
func set_pace(pace: float) -> void:
	set(StringName("parameters/%s_pace/scale" % _SLOTS[_slot]), pace)


func _add_upper_body(tree: AnimationNodeBlendTree, skeleton: Skeleton3D) -> void:
	super(tree, skeleton)
	(tree.get_node(_GESTURE) as AnimationNodeAnimation).animation = _resolve(&"point")
	tree.add_node(&"gesture_seek", AnimationNodeTimeSeek.new())
	tree.disconnect_node(&"upper", 1)
	tree.connect_node(&"gesture_seek", 0, _GESTURE)
	tree.connect_node(&"upper", 1, &"gesture_seek")


func _resolve(clip: StringName) -> StringName:
	if not _clips.has_animation(clip) and _HERS.has(clip):
		return _resolve(_HERS[clip])
	return super(clip)
