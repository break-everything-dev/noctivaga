class_name Sleepwalker
extends Node3D
## One of the young men who set out before the Wanderer: walks up a path to an open door, in the
## Redoubt's armour, with nobody at home behind his eyes.
##
## He cannot be stopped by standing in his way. Only [method wake_up] stops him.

## He has gone through the door.
signal went_in

const MODEL := "res://assets/models/youth/youth.glb"
const _TURN_TIME := 0.8
const _FADE_BEFORE := 3.0
## Metres to either side that he sways from the middle of the path.
const _WANDER := 0.55

@export var route: Path3D
## Metres along the route where he is at the beginning.
@export var starts_at := 0.0
@export var speed := 0.6
@export var is_walking := true
## Metres beside the middle of the path.
@export var beside := 0.0

var along := 0.0

var _phase := randf() * TAU
var _animations: AnimationPlayer
var _is_awake := false

@onready var _model: Node3D = $Model


func _ready() -> void:
	along = starts_at
	if ResourceLoader.exists(MODEL):
		for child in _model.get_children():
			child.queue_free()
		var body := (load(MODEL) as PackedScene).instantiate()
		_model.add_child(body)
		Face.attach(body)
	var players := _model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_animations = players[0] as AnimationPlayer
	_play(&"trance_walk")
	_stand(1.0)


func _physics_process(delta: float) -> void:
	if not is_walking or _is_awake:
		return
	along += speed * delta
	_stand(delta)
	if left() <= 0.0:
		is_walking = false
		visible = false
		went_in.emit()


## Metres to the door.
func left() -> float:
	return route.curve.get_baked_length() - along


## Out of the dream. He stands where he is, and knows where that is.
func wake_up() -> void:
	_is_awake = true
	_play(&"wake")


## Runs along a chain of points and is gone.
func run_home(points: PackedVector3Array, pace: float = 4.6) -> void:
	_play(&"run")
	for point in points:
		var offset := (point - global_position) * Vector3(1.0, 0.0, 1.0)
		if offset.length() < 0.5:
			continue
		var tween := create_tween().set_parallel()
		var heading := atan2(-offset.x, -offset.z)
		tween.tween_property(self, "global_position", point, offset.length() / pace)
		var turned := rotation.y + angle_difference(rotation.y, heading)
		tween.tween_property(self, "rotation:y", turned, 0.35)
		await tween.finished
	visible = false


func _stand(delta: float) -> void:
	var curve := route.curve
	var here := curve.sample_baked(along)
	var ahead := curve.sample_baked(minf(along + 0.8, curve.get_baked_length()))
	var way := (ahead - here) * Vector3(1.0, 0.0, 1.0)
	if way.is_zero_approx():
		way = -global_basis.z
	way = way.normalized()
	var sway := beside + sin(along * 0.35 + _phase) * _WANDER
	var spot := route.to_global(here) + way.cross(Vector3.UP) * sway
	var region := Region.at(get_tree(), spot)
	if region != null:
		spot.y = region.height_at(spot)
	global_position = spot
	var heading := atan2(-way.x, -way.z) + sin(along * 0.9 + _phase) * 0.12
	rotation.y = lerp_angle(rotation.y, heading, 1.0 - exp(-delta / _TURN_TIME))


func _play(animation: StringName) -> void:
	if _animations != null and _animations.has_animation(animation):
		_animations.play(animation, 0.4)
