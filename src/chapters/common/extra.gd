class_name Extra
extends Node3D
## Somebody who is only there for a scene: the Master, a watchman, a face in the crowd.
##
## An actor for [Sequence]: he walks where he is told and plays what he is told, stands on the
## ground of the region, and has no mind of his own. Takes his model from
## [code]assets/models/<name>/<name>.glb[/code]; until it exists, a plain person of his height.

const _MODEL := "res://assets/models/%s/%s.glb"
const _PERSON := preload("res://assets/models/people/person.res")
const _BLEND := 0.3
## Metres per second at which the walking animation was made.
const _STRIDE_SPEED := 1.35

@export var model_name: StringName = &"monstruwacan"
@export var height := 1.76
@export var rests: StringName = &"idle"
## Colour of his clothes while he has no model.
@export var cloth := Color(0.20, 0.19, 0.22)

var _clips: AnimationPlayer
var _walk: Tween


func _ready() -> void:
	var model := Node3D.new()
	model.rotation.y = PI  # models face +Z
	add_child(model)
	var path := _MODEL % [model_name, model_name]
	if ResourceLoader.exists(path):
		var body := (load(path) as PackedScene).instantiate()
		model.add_child(body)
		var found := body.find_children("*", "AnimationPlayer", true, false)
		_clips = found[0] as AnimationPlayer if not found.is_empty() else null
	else:
		model.add_child(_stand_in())
	play_animation(rests)


func play_animation(animation: StringName) -> void:
	if _clips != null and _clips.has_animation(animation):
		_clips.speed_scale = 1.0
		_clips.play(animation, _BLEND)


func place_at(where: Transform3D) -> void:
	if _walk != null:
		_walk.kill()
	global_position = _on_ground(where.origin)
	rotation = Vector3(0.0, where.basis.get_euler().y, 0.0)
	reset_physics_interpolation()
	play_animation(rests)


## Walks straight to a point and returns on arrival.
func walk_to(point: Vector3, speed: float = 1.2) -> void:
	var from := global_position
	var way := (point - from) * Vector3(1.0, 0.0, 1.0)
	if way.length() < 0.05:
		return
	if _walk != null:
		_walk.kill()
	play_animation(&"walk")
	if _clips != null:
		_clips.speed_scale = speed / _STRIDE_SPEED
	_walk = create_tween()
	var turn := lerp_angle(rotation.y, atan2(-way.x, -way.z), 1.0)
	_walk.tween_property(self, "rotation:y", turn, 0.4)
	_walk.parallel().tween_method(
		func(share: float) -> void: global_position = _on_ground(from + way * share),
		0.0,
		1.0,
		way.length() / speed
	)
	await _walk.finished
	play_animation(rests)


func _on_ground(point: Vector3) -> Vector3:
	var region := Region.at(get_tree(), point)
	return Vector3(point.x, region.height_at(point), point.z) if region != null else point


func _stand_in() -> Node3D:
	var body := MeshInstance3D.new()
	body.mesh = _PERSON
	var tall := _PERSON.get_aabb().size.y
	body.scale = Vector3.ONE * height / tall
	var clothes := StandardMaterial3D.new()
	clothes.albedo_color = cloth
	clothes.roughness = 0.95
	body.material_override = clothes
	return body
