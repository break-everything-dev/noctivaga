class_name HoundTrackState
extends HoundState
## Something caught its ear. It stands and listens, noses its way along the sounds it remembers,
## then casts about in the direction they were going.

enum Phase { LISTEN, FOLLOW, NOSE }

const _ARRIVED := 1.4
const _PATIENCE := 9.0

var _phase := Phase.LISTEN
var _goal := Vector3.ZERO
var _phase_time := 0.0
var _casts_left := 0
var _nosed_at := Vector3.INF


func enter(_message: Dictionary = {}) -> void:
	_casts_left = tuning.casts
	_nosed_at = Vector3.INF
	hound.animator.stop_action()
	hound.voice(&"hound_alert")
	_begin(Phase.LISTEN)


func think(_passed: float) -> void:
	var awareness := hound.senses.state
	if awareness == Senses.Awareness.HUNTING:
		go(&"Hunt")
	elif awareness == Senses.Awareness.UNAWARE:
		go(&"Roam")
	elif _phase == Phase.FOLLOW and not hound.trail.is_cold():
		# Fresh sounds pull it on at once.
		if hound.trail.newest().distance_to(_nosed_at) > 3.0:
			_goal = hound.trail.newest()
			_casts_left = tuning.casts


func physics_tick(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.LISTEN:
			hound.mover.stand(delta, hound.offset_to(hound.senses.last_known))
			if _phase_time >= tuning.listen_time and _wants_to_look():
				_goal = hound.senses.last_known
				_begin(Phase.FOLLOW)
		Phase.FOLLOW:
			var left := hound.mover.travel_to(_goal, tuning.track_speed, delta)
			if left < _ARRIVED or _phase_time > _PATIENCE:
				_begin(Phase.NOSE)
		Phase.NOSE:
			hound.mover.stand(delta)
			if _phase_time >= tuning.nose_time:
				_cast_on()


## A single faint sound only makes it raise its head.
func _wants_to_look() -> bool:
	return hound.senses.state >= Senses.Awareness.SEEKING


func _begin(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0
	if phase == Phase.NOSE:
		_nosed_at = _goal
		hound.animator.play(&"sniff", 0.0, 0.25)
		hound.voice(&"hound_sniff")
	else:
		hound.animator.stop_action()


func _cast_on() -> void:
	if _casts_left <= 0:
		_begin(Phase.LISTEN)
		return
	_casts_left -= 1
	var ahead := hound.trail.direction()
	if ahead.is_zero_approx():
		ahead = hound.mover.forward()
	# Wider with every try, to one side and then the other.
	var width := (tuning.casts - _casts_left) * 0.35
	ahead = ahead.rotated(Vector3.UP, width * (1.0 if _casts_left % 2 == 0 else -1.0))
	_goal = hound.global_position + ahead * tuning.cast_distance
	_begin(Phase.FOLLOW)
