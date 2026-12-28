class_name HurledStone
extends Node3D
## A stone thrown at somebody: it flies in an honest arc that can be seen and stepped out of.

## It has come down, or hit someone.
signal ended(at: Vector3)

const SCENE := "res://src/creatures/common/hurled_stone.tscn"
const _LIFETIME := 5.0
const _TUMBLE := 9.0

## Metres at which its fall is heard. Nobody hears it when 0.
@export var clatter := 0.0

var _velocity := Vector3.ZERO
var _gravity := 0.0
var _age := 0.0
var _thrower: Node3D
var _axis := Vector3.RIGHT

@onready var _edge: Hitbox = $Edge
@onready var _mesh: Node3D = $Mesh


## Throws a stone from one point so that it comes down on another after [param seconds].
static func hurl(from: Vector3, to: Vector3, seconds: float, blow: DamageInfo) -> HurledStone:
	var stone: HurledStone = (load(SCENE) as PackedScene).instantiate()
	stone._gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
	stone._velocity = (to - from) / seconds + Vector3.UP * 0.5 * stone._gravity * seconds
	stone._thrower = blow.source
	blow.source.get_parent().add_child(stone)
	stone.global_position = from
	stone.reset_physics_interpolation()
	stone._edge.team = (
		&"redoubt" if blow.source.is_in_group(Bond.COMPANION_GROUP) else stone._edge.team
	)
	stone._edge.activate(blow)
	return stone


func _ready() -> void:
	_axis = Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3), randf_range(-1, 1)).normalized()
	_edge.landed.connect(_on_landed)


func _physics_process(delta: float) -> void:
	_age += delta
	_velocity += Vector3.DOWN * _gravity * delta
	var next := global_position + _velocity * delta
	_mesh.rotate(_axis, _TUMBLE * delta)
	var query := PhysicsRayQueryParameters3D.create(global_position, next, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_come_down(hit["position"] as Vector3, hit["collider"] as CollisionObject3D)
	elif _age > _LIFETIME:
		queue_free()
	else:
		global_position = next


func _come_down(at: Vector3, ground: CollisionObject3D) -> void:
	Audio.sfx(StringName("stone_%s" % Surface.of(ground, at)), at)
	# His own stones never fool him; hers are thrown to be heard.
	if clatter > 0.0:
		var is_hers := _thrower != null and _thrower.is_in_group(Bond.COMPANION_GROUP)
		Events.noise_made.emit(at, clatter, self if is_hers else _thrower)
	_end(at)


func _on_landed(_target: Hurtbox, info: DamageInfo) -> void:
	Audio.sfx(&"stone_flesh", info.at)
	_end(global_position)


func _end(at: Vector3) -> void:
	ended.emit(at)
	queue_free()
