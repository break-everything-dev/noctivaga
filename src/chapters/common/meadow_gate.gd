class_name MeadowGate
extends Node3D
## The gate that sticks. Lift it, then push. The first one stood in a summer meadow; the second was
## made to his description, wrong on purpose.
##
## It hangs at the origin and closes the way along X; it opens away from +Z.

signal opened

const _LIFT := 0.055
const _WIDE := deg_to_rad(82.0)

@export var spot: Interactable
@export var leaf: Node3D
## What stops him while it is shut.
@export var bar: CollisionShape3D

var is_open := false


func _ready() -> void:
	spot.used.connect(func(_by: Node3D) -> void: open())


## It gives a little, sticks, is lifted, and swings.
func open() -> void:
	if is_open:
		return
	is_open = true
	spot.enabled = false
	Audio.sfx(&"gate_meadow", self)
	var tween := create_tween()
	tween.tween_property(leaf, "rotation:y", deg_to_rad(1.6), 0.18)
	tween.tween_property(leaf, "rotation:y", 0.0, 0.22)
	tween.tween_property(leaf, "position:y", _LIFT, 0.35).set_trans(Tween.TRANS_SINE)
	tween.tween_property(leaf, "rotation:y", _WIDE, 1.5).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(leaf, "position:y", 0.0, 0.5).set_delay(0.25)
	tween.tween_property(leaf, "rotation:y", _WIDE - 0.05, 0.7).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(0.9, false, true).timeout
	bar.set_deferred(&"disabled", true)
	opened.emit()
