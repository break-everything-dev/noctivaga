class_name Footsteps
extends Node
## Turns walking into sound: one step at a time, by gait and by what is underfoot.
##
## Steps fall when a foot of the drawn body comes down. If it has none, or a gait hides them, the
## distance covered decides, so he can never walk without being heard.

signal stepped(surface: StringName, is_left: bool)

## Metres between two steps by gait, as the animations walk them.
const _STRIDE_CROUCH := 0.79
const _STRIDE_WALK := 1.02
const _STRIDE_JOG := 1.53
const _STRIDE_SPRINT := 1.89
## Strides without a visible step after which one falls all the same.
const _LONGEST_SILENCE := 1.7
## Two steps closer than this share of a stride are one.
const _SHORTEST_STEP := 0.4

## Loudness of each surface; 1 is ordinary ash and dust.
@export var surface_noise: Dictionary[StringName, float] = {
	&"ash": 1.0,
	&"moss": 0.55,
	&"rock": 1.25,
	&"gravel": 1.6,
	&"metal": 1.8,
	&"water": 1.5,
	&"grass": 0.7,
}

var _travelled := 0.0
var _is_left := false
var _surface := Surface.DEFAULT

@onready var _player := owner as Player


func _ready() -> void:
	await _player.ready
	_player.animator.foot_planted.connect(_on_foot_planted)


func _physics_process(delta: float) -> void:
	var motion := _player.locomotion
	if not _player.is_on_floor() or motion.speed() < 0.3:
		_travelled = 0.0
		return
	_travelled += motion.speed() * delta
	var patience := _LONGEST_SILENCE if _player.animator.has_feet() else 1.0
	if _travelled >= _stride(motion.speed()) * patience:
		_step(not _is_left)


## Metres at which his movement can be heard at this moment; 0 when he stands.
func noise_radius() -> float:
	var tuning := _player.tuning
	var speed := _player.locomotion.speed()
	if speed < 0.3:
		return 0.0
	var radius := 0.0
	if _player.stance == Player.Stance.CROUCH or _player.is_listening():
		radius = tuning.crouch_noise
	elif speed <= tuning.walk_speed * 1.1:
		radius = tuning.walk_noise
	else:
		var hurry := inverse_lerp(tuning.jog_speed, tuning.sprint_speed, speed)
		radius = lerpf(tuning.jog_noise, tuning.sprint_noise, clampf(hurry, 0.0, 1.0))
	if _player.bond.is_holding_hand():
		radius *= tuning.hand_noise
	return radius * surface_noise.get(_surface, 1.0)


func make_noise(radius: float) -> void:
	Events.noise_made.emit(_player.global_position, radius, _player)


func _on_foot_planted(is_left: bool) -> void:
	if _travelled >= _stride(_player.locomotion.speed()) * _SHORTEST_STEP:
		_step(is_left)


func _step(is_left: bool) -> void:
	_travelled = 0.0
	_is_left = is_left
	_surface = _find_surface()
	var radius := noise_radius()
	var softness := linear_to_db(clampf(radius / _player.tuning.sprint_noise, 0.15, 1.0))
	Audio.sfx(StringName("step_%s" % _surface), _player.global_position, softness)
	make_noise(radius)
	stepped.emit(_surface, _is_left)


func _stride(speed: float) -> float:
	var tuning := _player.tuning
	if _player.stance == Player.Stance.CROUCH:
		return _STRIDE_CROUCH
	if speed <= tuning.walk_speed:
		return _STRIDE_WALK
	if speed <= tuning.jog_speed:
		return remap(speed, tuning.walk_speed, tuning.jog_speed, _STRIDE_WALK, _STRIDE_JOG)
	return remap(speed, tuning.jog_speed, tuning.sprint_speed, _STRIDE_JOG, _STRIDE_SPRINT)


## Asks the ground what it is: metadata [code]surface[/code] on the body wins, then the name of
## its physics material.
func _find_surface() -> StringName:
	var from := _player.global_position + Vector3.UP * 0.4
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN, Layers.WORLD)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return _surface
	return Surface.of(hit["collider"] as CollisionObject3D, hit["position"] as Vector3)
