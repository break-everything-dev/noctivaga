class_name Hurtbox
extends Area3D
## The part of a body that can be struck. Passes blows on to its [Health].

## Sent for every blow that gets through, before the health changes.
signal struck(info: DamageInfo)
## Sent for a blow that met a safe moment, such as a dodge.
signal evaded(info: DamageInfo)

## Hitboxes never strike their own team. Usually [code]&"redoubt"[/code] or
## [code]&"night"[/code].
@export var team: StringName = &"night"
@export var health: Health

## Multiplies incoming damage; the player's comes from [Balance].
var damage_scale := 1.0

var _safe_until := 0


func _ready() -> void:
	collision_layer = Layers.HURTBOX
	collision_mask = 0
	monitoring = false


## Lets every blow pass for a while. Counted in physics time, so it is exact at any frame rate.
func make_safe(seconds: float) -> void:
	var ticks := ceili(seconds * Engine.physics_ticks_per_second)
	_safe_until = maxi(_safe_until, Engine.get_physics_frames() + ticks)


func is_safe() -> bool:
	return Engine.get_physics_frames() < _safe_until


## Returns true if the blow got through.
func receive(info: DamageInfo) -> bool:
	if is_safe():
		evaded.emit(info)
		return false
	info.amount *= damage_scale
	struck.emit(info)
	if health != null:
		health.damage(info)
	return true
