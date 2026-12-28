class_name Headland
extends Node3D
## The Headland From Which Strange Things Peer. Faces -Z.
##
## "Constantly, I saw things peer over the edge, coming forward a little into the light of the
## Kilns, and drawing back swiftly into the shadows." Slowly up, quickly gone.

## Seconds between one peering and the next, on average.
@export var every := 4.0
## All of them at once hold still and look at one place. For the day the Land is awake.
@export var all_look := false

var _wait := 1.5
var _busy: Dictionary[Node3D, bool] = {}

@onready var _heads: Node3D = $Heads


func _ready() -> void:
	for head: Node3D in _heads.get_children():
		head.set_meta(&"rest", head.position.y)
		head.position.y -= 34.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = every * randf_range(0.4, 1.7) * (0.12 if all_look else 1.0)
	var free: Array[Node3D] = []
	for head: Node3D in _heads.get_children():
		if not _busy.get(head, false):
			free.append(head)
	if not free.is_empty():
		_peer(free.pick_random())


func _peer(head: Node3D) -> void:
	_busy[head] = true
	var rest := head.get_meta(&"rest") as float
	var tween := create_tween()
	(
		tween
		. tween_property(head, "position:y", rest - randf_range(0.0, 6.0), randf_range(3.0, 6.5))
		. set_trans(Tween.TRANS_SINE)
	)
	tween.tween_property(
		head, "rotation:y", head.rotation.y + randf_range(-0.5, 0.5), randf_range(1.2, 3.0)
	)
	if all_look:
		return
	tween.tween_interval(randf_range(0.5, 4.0))
	(
		tween
		. tween_property(head, "position:y", rest - 34.0, 0.55)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN)
	)
	tween.tween_callback(func() -> void: _busy[head] = false)
