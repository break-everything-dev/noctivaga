class_name Scorch
extends Node3D
## The heat of the Fountain on the ledge: while the flame stands, whoever it can see is burnt.
## Behind a pillar of rock it is only warm.

## Metres within which it burns.
@export var reach := 34.0
@export var damage_per_second := 26.0
## Seconds in the blaze before it hurts, so that a late step is forgiven.
@export var grace := 0.55
@export var rhythm: FountainRhythm

var player: Player

var _burning_for := 0.0
var _until_hurt := 0.0


func _ready() -> void:
	Events.player_ready.connect(func(who: Node3D) -> void: player = who as Player)


func _physics_process(delta: float) -> void:
	if player == null:
		return
	if rhythm.level < 0.5 or not _reaches(player.global_position + Vector3.UP * 1.1):
		_burning_for = maxf(_burning_for - delta * 2.0, 0.0)
		return
	if _burning_for <= 0.0:
		Audio.sfx(&"scorch", player.global_position)
	_burning_for += delta
	_until_hurt -= delta
	if _burning_for >= grace and _until_hurt <= 0.0:
		_until_hurt = 0.75
		player.vigour.hurtbox.receive(DamageInfo.create(damage_per_second * 0.75, &"generic"))


func _reaches(point: Vector3) -> bool:
	if global_position.distance_to(point) > reach:
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position, point, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
