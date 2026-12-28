class_name MeadowGate
extends Node3D
## The gate that sticks. Lift it, then push. The first one stood in a summer meadow; the second was
## made to his description, wrong on purpose.
##
## It hangs at the origin and closes the way along X; it opens away from +Z.

signal opened

const _LIFT := 0.055
const _WIDE := deg_to_rad(82.0)
## How long it stays lifted for somebody who does not push.
const _HELD_FOR := 3.0
const _PUSH := 0.3

@export var spot: Interactable
@export var leaf: Node3D
## What stops him while it is shut.
@export var bar: CollisionShape3D

var is_open := false

var _lifted_for := -1.0
var _pushed_for := 0.0


func _ready() -> void:
	spot.used.connect(func(by: Node3D) -> void: lift(by as Player))
	set_physics_process(false)


## Up off its latch, by holding. Then it wants to be pushed: a step forward, into it.
func lift(_by: Player) -> void:
	if is_open or _lifted_for >= 0.0:
		return
	_lifted_for = 0.0
	_pushed_for = 0.0
	Audio.sfx(&"door_metal", self, -8.0)
	create_tween().tween_property(leaf, "position:y", _LIFT, 0.2)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_lifted_for += delta
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	var push := -(global_basis.inverse() * player.wish()).z if player != null else 0.0
	_pushed_for = _pushed_for + delta if push > _PUSH else 0.0
	if _pushed_for > 0.12:
		set_physics_process(false)
		open()
	elif _lifted_for > _HELD_FOR:
		# It drops back, as it always has.
		set_physics_process(false)
		_lifted_for = -1.0
		create_tween().tween_property(leaf, "position:y", 0.0, 0.14).set_ease(Tween.EASE_IN)


## It is up, and swings.
func open() -> void:
	if is_open:
		return
	is_open = true
	spot.enabled = false
	Audio.sfx(&"gate_meadow", self)
	var tween := create_tween()
	tween.tween_property(leaf, "position:y", _LIFT, 0.05)
	tween.tween_property(leaf, "rotation:y", _WIDE, 1.5).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(leaf, "position:y", 0.0, 0.5).set_delay(0.25)
	tween.tween_property(leaf, "rotation:y", _WIDE - 0.05, 0.7).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(0.9, false, true).timeout
	bar.set_deferred(&"disabled", true)
	opened.emit()
