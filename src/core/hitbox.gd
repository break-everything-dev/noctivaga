class_name Hitbox
extends Area3D
## The striking part of an attack. Dormant until [method activate].
##
## It asks the physics space directly each tick instead of waiting for overlap signals, which
## arrive a tick late and can miss a fast swing altogether.

## Sent once for each hurtbox that a blow got through to.
signal landed(target: Hurtbox, info: DamageInfo)

const _MOST_TARGETS := 16

@export var team: StringName = &"night"

var _info: DamageInfo
var _struck: Array[Hurtbox] = []


func _ready() -> void:
	collision_layer = Layers.HITBOX
	collision_mask = Layers.HURTBOX
	monitoring = false
	set_physics_process(false)


## Strikes everything it touches, each target once, until [method deactivate].
func activate(info: DamageInfo) -> void:
	_info = info
	_struck.clear()
	set_physics_process(true)
	_sweep()


func deactivate() -> void:
	set_physics_process(false)


func is_active() -> bool:
	return is_physics_processing()


func _physics_process(_delta: float) -> void:
	_sweep()


func _sweep() -> void:
	var space := get_world_3d().direct_space_state
	for child in get_children():
		var shape_node := child as CollisionShape3D
		if shape_node == null or shape_node.disabled:
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape_node.shape
		query.transform = shape_node.global_transform
		query.collision_mask = collision_mask
		query.collide_with_areas = true
		query.collide_with_bodies = false
		for overlap in space.intersect_shape(query, _MOST_TARGETS):
			_strike(overlap["collider"] as Hurtbox)


func _strike(target: Hurtbox) -> void:
	if target == null or target.team == team or target in _struck:
		return
	_struck.append(target)
	var info := _info.copy()
	info.at = target.global_position
	var origin := info.source.global_position if info.source != null else global_position
	info.direction = (target.global_position - origin) * Vector3(1, 0, 1)
	info.direction = info.direction.normalized()
	if target.receive(info):
		landed.emit(target, info)
