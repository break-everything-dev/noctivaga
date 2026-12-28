class_name TrainingDummy
extends Node3D
## Stands still and takes it. It gets up again, so that there is always something to strike.

const _RISE_AFTER := 2.5
const _TILT := 0.35

@onready var _health: Health = $Health
@onready var _post: Node3D = $Post


func _ready() -> void:
	add_to_group(&"creature")
	_health.damaged.connect(_on_damaged)
	_health.depleted.connect(_on_depleted)


func _on_damaged(info: DamageInfo) -> void:
	var axis := Vector3.UP.cross(info.direction)
	if axis.is_zero_approx():
		return
	var tween := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_post.basis = Basis(axis.normalized(), _TILT)
	tween.tween_property(_post, "basis", Basis.IDENTITY, 0.8)


func _on_depleted(_info: DamageInfo) -> void:
	_post.hide()
	await get_tree().create_timer(_RISE_AFTER, false).timeout
	_health.restore()
	_post.show()
