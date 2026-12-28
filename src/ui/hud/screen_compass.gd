class_name ScreenCompass
extends RefCounted
## Where on the screen something in the world is, and where at the edge to show what is out of view.
##
## The edge works like a compass that lies on the screen: ahead is the picture itself, the sides are
## the left and right edges, and what is behind slides down to the middle of the lower edge.

## Metres beyond which something is simply far off.
const FAR := 120.0

const _SQUARENESS := 0.42

## Whether the thing itself can be seen at [member at].
var is_in_view := false
var at := Vector2.ZERO
## Points from the middle of the screen towards the thing.
var outward := Vector2.UP


## Finds [param place] inside [param frame], the part of the screen that may be used.
static func locate(camera: Camera3D, place: Vector3, frame: Rect2) -> ScreenCompass:
	var found := ScreenCompass.new()
	var seen := camera.global_transform.affine_inverse() * place
	var bearing := atan2(seen.x, -seen.z)
	if seen.z < -0.1:
		found.at = camera.unproject_position(place)
		found.is_in_view = frame.has_point(found.at)
		if found.is_in_view:
			found.outward = (found.at - frame.get_center()).normalized()
			return found
	var half := _half_view(camera, frame.size.aspect())
	if absf(bearing) < half:
		# In front, but above or below the picture.
		found.at = found.at.clamp(frame.position, frame.end)
		found.outward = Vector2(0.0, signf(found.at.y - frame.get_center().y))
		return found
	var turn := remap(absf(bearing), half, PI, PI / 2.0, PI) * signf(bearing)
	found.at = edge_point(turn, frame)
	found.outward = (found.at - frame.get_center()).normalized()
	return found


## A point on the edge: 0 is the top, a quarter turn is the right side, half a turn the bottom.
static func edge_point(turn: float, frame: Rect2) -> Vector2:
	var across := signf(sin(turn)) * pow(absf(sin(turn)), _SQUARENESS)
	var down := -signf(cos(turn)) * pow(absf(cos(turn)), _SQUARENESS)
	return frame.get_center() + Vector2(across, down) * frame.size / 2.0


## Text id of the direction in words, as in "to the left".
static func direction_id(camera: Camera3D, place: Vector3) -> StringName:
	var seen := camera.global_transform.affine_inverse() * place
	var flat := Vector2(seen.x, seen.z).length()
	if absf(place.y - camera.global_position.y) > flat * 1.2 + 2.0:
		return &"caption.above" if place.y > camera.global_position.y else &"caption.below"
	var bearing := atan2(seen.x, -seen.z)
	if absf(bearing) > PI * 0.72:
		return &"caption.behind"
	if absf(bearing) > PI * 0.18:
		return &"caption.right" if bearing > 0.0 else &"caption.left"
	return &"caption.far" if flat > FAR else &"caption.ahead"


static func _half_view(camera: Camera3D, aspect: float) -> float:
	# The camera keeps its height, so the width follows from the shape of the picture.
	return atan(tan(deg_to_rad(camera.fov) / 2.0) * aspect)
