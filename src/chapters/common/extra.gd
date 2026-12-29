class_name Extra
extends Node3D
## Somebody who is only there for a scene: the Master, a watchman, a face in the crowd.
##
## An actor for [Sequence]: he walks where he is told and plays what he is told, stands on the
## ground of the region, and has no mind of his own. Takes his model from
## [code]assets/models/<name>/<name>.glb[/code]; until it exists, a plain person of his height.

const _MODEL := "res://assets/models/%s/%s.glb"
const _BLEND := 0.3
## Metres per second at which the walking animation was made.
const _STRIDE_SPEED := 1.35
## Cloth has bones of its own on every body and is left alone.
const _CLOTH := "cloak_"

@export var model_name: StringName = &"monstruwacan"
## Whose clips he can play besides his own. Works for bodies with the same bones, such as Naani and
## Mirdath, who are one woman; hair and cloth keep their shape.
@export var borrows: StringName = &""
@export var height := 1.76
@export var rests: StringName = &"idle"
## What stands there while he has no model, and the colour of its clothes.
@export var stand_in: Mesh = preload("res://assets/models/people/person.res")
@export var cloth := Color(0.20, 0.19, 0.22)

var _clips: AnimationPlayer
var _walk: Tween
var _look: HeadLook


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
		Face.attach(body)
		if borrows != &"" and _clips != null:
			_borrow_clips(body)
	else:
		model.add_child(_plain_figure())
	play_animation(rests)


func play_animation(animation: StringName) -> void:
	if _clips == null:
		return
	var borrowed := StringName("borrowed/%s" % animation)
	var clip := animation if _clips.has_animation(animation) else borrowed
	if _clips.has_animation(clip):
		_clips.speed_scale = 1.0
		_clips.play(clip, _BLEND)


## Plays only a piece of an animation, between two seconds of it, and holds the last picture.
func play_part(animation: StringName, from: float, to: float, pace: float = 1.0) -> void:
	if _clips == null:
		return
	var borrowed := StringName("borrowed/%s" % animation)
	var clip := animation if _clips.has_animation(animation) else borrowed
	if _clips.has_animation(clip):
		_clips.speed_scale = 1.0
		_clips.play_section(clip, from, to, _BLEND, pace)


## Turns his head and his eyes to somebody or something as far as they go; null lets them go.
func look_at_somebody(target: Node3D) -> void:
	if _look == null and skeleton() != null:
		_look = HeadLook.new()
		_look.bone_name = "head"
		skeleton().add_child(_look)
		# Before the face, whose eyes start from where the head has turned to.
		skeleton().move_child(_look, 0)
	if _look != null:
		_look.follow(target)
	var face := Face.of(self)
	if face != null:
		face.watch(target)


## The skeleton he moves by, or null for a plain figure.
func skeleton() -> Skeleton3D:
	var found := find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null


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


func _borrow_clips(body: Node) -> void:
	var path := _MODEL % [borrows, borrows]
	if not ResourceLoader.exists(path):
		return
	var lender := (load(path) as PackedScene).instantiate()
	var bones := skeleton()
	var mine := str(body.get_path_to(bones))
	var clips := AnimationLibrary.new()
	for node in lender.find_children("*", "AnimationPlayer", true, false):
		var from := node as AnimationPlayer
		for title in from.get_animation_list():
			if not _clips.has_animation(title):
				clips.add_animation(title, _fitted(from.get_animation(title), mine, bones))
	lender.free()
	_clips.add_animation_library(&"borrowed", clips)


## The same movement on this body.
func _fitted(clip: Animation, to: String, bones: Skeleton3D) -> Animation:
	var fitted := clip.duplicate() as Animation
	for track in range(fitted.get_track_count() - 1, -1, -1):
		var bone := String(fitted.track_get_path(track).get_concatenated_subnames())
		if bone.begins_with(_CLOTH) or bones.find_bone(bone) < 0:
			fitted.remove_track(track)
		else:
			fitted.track_set_path(track, NodePath("%s:%s" % [to, bone]))
	return fitted


func _on_ground(point: Vector3) -> Vector3:
	var region := Region.at(get_tree(), point)
	return Vector3(point.x, region.height_at(point), point.z) if region != null else point


func _plain_figure() -> Node3D:
	var body := MeshInstance3D.new()
	body.mesh = stand_in
	var tall := stand_in.get_aabb().size.y
	body.scale = Vector3.ONE * height / tall
	var clothes := StandardMaterial3D.new()
	clothes.albedo_color = cloth
	clothes.roughness = 0.95
	clothes.vertex_color_use_as_albedo = stand_in.resource_path.contains("mourner")
	body.material_override = clothes
	return body
