class_name HoundRoamState
extends HoundState
## At peace: trots from place to place with its nose down, and stops to sniff.

const _ARRIVED := 1.2
## Seconds after which it gives up on a place it cannot get to.
const _PATIENCE := 14.0

var _goal := Vector3.ZERO
var _sniff_left := 0.0
var _walked_for := 0.0
var _pace := 1.0


func enter(_message: Dictionary = {}) -> void:
	hound.animator.stop_action()
	hound.animator.look_at(null)
	_pick_place()
	# So that a pack does not set off like one machine.
	_begin_sniffing(randf_range(0.2, tuning.sniff_time.y))


func physics_tick(delta: float) -> void:
	if _sniff_left > 0.0:
		_sniff_left -= delta
		hound.mover.stand(delta)
		if _sniff_left <= 0.0:
			hound.animator.stop_action()
		return
	_walked_for += delta
	var left := hound.mover.travel_to(_goal, tuning.trot_speed * _pace, delta)
	if left < _ARRIVED or _walked_for > _PATIENCE:
		_pick_place()
		_begin_sniffing(randf_range(tuning.sniff_time.x, tuning.sniff_time.y))


func _pick_place() -> void:
	_walked_for = 0.0
	_pace = randf_range(0.7, 1.0)
	_goal = hound.pack.next_haunt(hound) if hound.pack != null else hound.home.origin


func _begin_sniffing(seconds: float) -> void:
	_sniff_left = seconds
	hound.animator.play(&"sniff", 0.0, 0.3)
	hound.voice(&"hound_sniff")
