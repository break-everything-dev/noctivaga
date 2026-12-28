class_name Springs
extends RefCounted
## Critically damped springs: the smoothest way to follow something that moves by itself.


## One step from [param value] towards [param target]. Returns the new value in x and the new
## speed in y. [param time] is roughly how long it takes to arrive.
static func damp(value: float, target: float, speed: float, time: float, delta: float) -> Vector2:
	if delta <= 0.0:
		return Vector2(value, speed)
	var omega := 2.0 / maxf(time, 0.0001)
	var decay := exp(-omega * delta)
	var change := value - target
	var pull := (speed + omega * change) * delta
	return Vector2(target + (change + pull) * decay, (speed - omega * pull) * decay)
