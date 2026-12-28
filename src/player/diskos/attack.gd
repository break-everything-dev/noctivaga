class_name Attack
extends RefCounted
## Keeps the time of one blow: drawing back, swinging, settling. Pure bookkeeping, so that the
## windows in which the player may chain or cancel can be tested to the frame.

enum Phase { OVER, DRAW_BACK, SWING, SETTLE }

var blow: BlowTuning
var phase := Phase.OVER
## While true the blow waits at the end of drawing back, because the button is still held.
var is_held := false

var _time := 0.0


func begin(new_blow: BlowTuning) -> void:
	blow = new_blow
	phase = Phase.DRAW_BACK
	is_held = false
	_time = 0.0


func stop() -> void:
	phase = Phase.OVER


## Moves on by [param delta] and returns true if that led into another phase.
func advance(delta: float) -> bool:
	if phase == Phase.OVER:
		return false
	var before := phase
	_time += delta
	if phase == Phase.DRAW_BACK and is_held:
		_time = minf(_time, blow.draw_back)
	elif _time >= blow.duration():
		phase = Phase.OVER
	elif _time >= blow.draw_back + blow.swing:
		phase = Phase.SETTLE
	elif _time >= blow.draw_back:
		phase = Phase.SWING
	return phase != before


func is_drawing_back() -> bool:
	return phase == Phase.DRAW_BACK


func is_settling() -> bool:
	return phase == Phase.SETTLE


func is_over() -> bool:
	return phase == Phase.OVER


## Anything but the swing itself may be broken off by a dodge.
func can_cancel() -> bool:
	return phase != Phase.SWING


func can_chain() -> bool:
	return is_over() or _time >= blow.draw_back + blow.chain_after


## Share of the step into the blow covered so far. It starts with the second half of drawing back
## and ends with the swing, so the weight arrives together with the blade.
func lunge_share() -> float:
	return smoothstep(blow.draw_back * 0.5, blow.draw_back + blow.swing, _time)
