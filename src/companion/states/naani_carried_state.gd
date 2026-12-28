class_name NaaniCarriedState
extends NaaniState
## In his arms. His arms place her every frame; she only breathes, and not much.

const _BREATH_EVERY := 5.2

var _until_breath := 1.0
var _layers := Vector2i.ZERO


func enter(_message: Dictionary = {}) -> void:
	_layers = Vector2i(naani.collision_layer, naani.collision_mask)
	naani.collision_layer = 0
	naani.collision_mask = 0
	naani.locomotion.halt()
	naani.look_at_something(null)
	naani.animator.play(&"carried")
	naani.animator.breathe(true)


func exit() -> void:
	naani.collision_layer = _layers.x
	naani.collision_mask = _layers.y
	naani.animator.breathe(false)
	naani.rotation = Vector3(0.0, naani.global_basis.get_euler().y, 0.0)


func physics_tick(delta: float) -> void:
	_until_breath -= delta
	if _until_breath <= 0.0:
		_until_breath = _BREATH_EVERY
		Audio.sfx(&"naani_breath_faint", naani)
