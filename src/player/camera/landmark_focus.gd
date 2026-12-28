class_name LandmarkFocus
extends Node
## Finds the landmark the player means when he holds [i]Look[/i], and notices when it has been
## seen.

## Degrees from the centre of the picture within which something counts as looked at.
const _SEEN_ANGLE := 9.0
const _SEEN_TIME := 1.2

var _landmark: Landmark
var _looked_for := 0.0
var _seen: Dictionary[StringName, bool] = {}


## Call every frame. Returns true while there is a landmark to frame.
func update(is_asked: bool, camera: Camera3D, delta: float) -> bool:
	if not is_asked:
		_landmark = null
	elif _landmark == null:
		_landmark = _find(camera, 180.0)
	_notice(camera, delta)
	return _landmark != null


func point() -> Vector3:
	return _landmark.global_position


## Looking at a landmark by oneself counts just as much as asking for it.
func _notice(camera: Camera3D, delta: float) -> void:
	var looked_at := _find(camera, _SEEN_ANGLE)
	if looked_at == null or _seen.has(looked_at.id):
		_looked_for = 0.0
		return
	_looked_for += delta
	if _looked_for >= _SEEN_TIME:
		_looked_for = 0.0
		_seen[looked_at.id] = true
		Events.landmark_seen.emit(looked_at.id)


## The landmark nearest to the centre of the view.
func _find(camera: Camera3D, widest_angle: float) -> Landmark:
	var best: Landmark = null
	var best_angle := deg_to_rad(widest_angle)
	for node in get_tree().get_nodes_in_group(Landmark.GROUP):
		var landmark := node as Landmark
		var offset := landmark.global_position - camera.global_position
		if offset.length() > landmark.reach or not landmark.is_visible_in_tree():
			continue
		var angle := (-camera.global_basis.z).angle_to(offset)
		if angle < best_angle:
			best = landmark
			best_angle = angle
	return best
