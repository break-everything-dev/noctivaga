class_name Unease
extends RefCounted
## What dreadful things do to the air around the Wanderer: sound goes out of it, and fear comes in.
##
## Several of them can be near at once, and each would undo what the other does. So they report
## here, and the strongest is what he feels.

## Seconds a report counts. Whoever is gone stops reporting.
const _FRESH := 0.6
const _SETTLE_TIME := 0.7
const _LEAST_CHANGE := 0.02

static var _reports: Dictionary[int, Vector3] = {}
static var _hush := 0.0


## [param hush] and [param dread] run from 0 to 1. Call it a few times a second while near.
static func report(who: Node, hush: float, dread: float) -> void:
	var now := Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	_reports[who.get_instance_id()] = Vector3(hush, dread, now)
	var worst := Vector2.ZERO
	for id: int in _reports.keys():
		if now - _reports[id].z > _FRESH:
			_reports.erase(id)
		else:
			worst = worst.max(Vector2(_reports[id].x, _reports[id].y))
	if absf(worst.x - _hush) > _LEAST_CHANGE or (worst.x == 0.0 and _hush > 0.0):
		_hush = worst.x
		Audio.hush(_hush, _SETTLE_TIME)
	var player := who.get_tree().get_first_node_in_group(Player.GROUP) as Player
	if player != null:
		player.set_dread(worst.y)


## Takes back everything [param who] has reported. Call it before leaving the stage.
static func lift(who: Node) -> void:
	if _reports.has(who.get_instance_id()):
		report(who, 0.0, 0.0)
		_reports.erase(who.get_instance_id())
