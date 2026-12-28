class_name AttackTurn
extends RefCounted
## Keeps blows apart in time, whoever strikes them.
##
## Before an attack announces itself it books the moment at which it will land. A moment too close
## to somebody else's is refused, so that a dodge from one blow never leads into the next. This
## holds between packs and between kinds, because everybody asks here.

static var _booked: Dictionary[int, int] = {}


## Books a landing in [param lands_in] seconds. Returns false if that is within [param spacing]
## seconds of another landing; try again at the next thought.
static func book(who: Node3D, lands_in: float, spacing: float) -> bool:
	var now := Engine.get_physics_frames()
	var lands := now + roundi(lands_in * Engine.physics_ticks_per_second)
	var apart := ceili(spacing * Engine.physics_ticks_per_second)
	for id: int in _booked.keys():
		if now - _booked[id] > apart:
			_booked.erase(id)
		elif id != who.get_instance_id() and absi(_booked[id] - lands) < apart:
			return false
	_booked[who.get_instance_id()] = lands
	return true


## Gives a moment back after an attack was broken off before it could land.
static func cancel(who: Node3D) -> void:
	_booked.erase(who.get_instance_id())
