class_name Fist
extends SkeletonModifier3D
## Keeps the fingers of one hand closed, whatever the rest of the body does.
##
## The way they close is taken from an animation in which the artist has closed them.

## Animations with her right hand shut round a stone, on her own body and on a borrowed one.
const _SHUT_IN: Array[StringName] = [&"lie", &"borrowed/lie"]
const _FINGERS: Array[String] = ["thumb_", "index_", "middle_", "ring_", "pinky_"]

var _held: Dictionary[int, Quaternion] = {}


## Returns null if the body knows no closed hand.
static func attach(skeleton: Skeleton3D, clips: AnimationPlayer, side: String) -> Fist:
	var fist := Fist.new()
	for title in _SHUT_IN:
		if clips != null and clips.has_animation(title):
			fist._learn(skeleton, clips.get_animation(title), "_%s" % side)
			break
	if fist._held.is_empty():
		fist.free()
		return null
	skeleton.add_child(fist)
	return fist


func _learn(skeleton: Skeleton3D, clip: Animation, side: String) -> void:
	for track in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var title := String(clip.track_get_path(track).get_concatenated_subnames())
		var is_finger := _FINGERS.any(func(part: String) -> bool: return title.begins_with(part))
		if is_finger and title.ends_with(side) and clip.track_get_key_count(track) > 0:
			_held[skeleton.find_bone(title)] = clip.track_get_key_value(track, 0) as Quaternion


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	for bone in _held:
		if bone >= 0:
			skeleton.set_bone_pose_rotation(bone, _held[bone])
