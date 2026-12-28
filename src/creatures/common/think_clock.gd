class_name ThinkClock
extends RefCounted
## Says when it is time to think again.
##
## Minds run at 8 to 15 thoughts a second while bodies move every tick. Clocks start out of step
## with each other, so that a dozen creatures never think in the same tick.

## Successive multiples of this spread evenly over a circle, however many there are.
const _GOLDEN := 0.618034

static var _next_phase := 0.0

## Multiplies the time between thoughts, for creatures that are far away and at peace.
var laziness := 1.0

var _interval := 0.1
var _waited := 0.0


func _init(thoughts_per_second: float) -> void:
	_interval = 1.0 / thoughts_per_second
	_next_phase = fmod(_next_phase + _GOLDEN, 1.0)
	_waited = _interval * _next_phase


## Call every tick. Returns the seconds since the last thought when the next is due, else 0.
func advance(delta: float) -> float:
	_waited += delta
	if _waited < _interval * laziness:
		return 0.0
	var passed := _waited
	_waited = 0.0
	return passed
