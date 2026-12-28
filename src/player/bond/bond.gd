class_name Bond
extends Node3D
## Holding her hand, and carrying her.
##
## The Wanderer only offers: where the hand is and how fast he goes. How she walks beside him is
## the companion's own business (she reads [method hand_anchor] while [member companion] is her).

const COMPANION_GROUP := &"companion"

## Metres at which a hand can be taken and beyond which it slips.
@export var reach := 2.0
@export var slip := 3.2
## Where she walks, relative to him: a little to the left and behind.
@export var hand_offset := Vector3(-0.72, 0.0, 0.28)
## The arms. A burden is held here.
@export var arms: RemoteTransform3D

## Whose hand he holds, or null.
var companion: Node3D
## Who lies in his arms, or null.
var burden: Node3D
## Her hand draws him down: she has heard something. She sets it, and lets go in time.
var pulls_down := false

var _was_reaching := false

@onready var _player := owner as Player


func _physics_process(_delta: float) -> void:
	if companion == null:
		return
	if companion.global_position.distance_to(_player.global_position) > slip:
		drop_hand()


## Follows the hand button: takes the nearest hand when it is pressed, lets go when released.
## A hand that a chapter gave him is kept until the button is used.
func set_reaching(on: bool) -> void:
	if on and not _was_reaching and companion == null and burden == null:
		var nearest := _nearest_companion()
		if nearest != null:
			take_hand(nearest)
	elif _was_reaching and not on:
		drop_hand()
	_was_reaching = on


func take_hand(who: Node3D) -> void:
	if companion == who or burden != null:
		return
	companion = who
	_player.hand_taken.emit(who)


func drop_hand() -> void:
	pulls_down = false
	if companion != null:
		companion = null
		_player.hand_dropped.emit()


## Where she should walk while he holds her hand.
func hand_anchor() -> Vector3:
	return _player.global_transform * hand_offset


func carry(who: Node3D) -> void:
	drop_hand()
	burden = who
	arms.remote_path = arms.get_path_to(who)
	_player.set_stance(Player.Stance.STAND)
	_player.diskos.spin(false)
	_player.picked_up.emit(who)


func put_down() -> void:
	if burden == null:
		return
	var who := burden
	burden = null
	arms.remote_path = NodePath()
	_player.put_down_burden.emit(who)


func is_holding_hand() -> bool:
	return companion != null


func is_carrying() -> bool:
	return burden != null


## True while either hand is not free.
func is_busy() -> bool:
	return is_holding_hand() or is_carrying()


func _nearest_companion() -> Node3D:
	var best: Node3D = null
	var best_distance := reach
	for node in get_tree().get_nodes_in_group(COMPANION_GROUP):
		var who := node as Node3D
		var distance := who.global_position.distance_to(_player.global_position)
		if distance < best_distance:
			best = who
			best_distance = distance
	return best
