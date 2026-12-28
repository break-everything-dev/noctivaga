class_name NaaniEvadeState
extends NaaniState
## Something wants her. She waits for it to commit, as he does, and is gone.

const _DASH_TIME := 0.55

var _from: Node3D
var _wait := 0.0
var _time := 0.0
var _way := Vector3.ZERO


func enter(message: Dictionary = {}) -> void:
	_from = message.get("from") as Node3D
	_wait = message.get("wait", 0.0)
	_time = 0.0
	_way = Vector3.ZERO
	naani.set_crouched(false)
	naani.animator.play(&"startle", 0.5)
	naani.look_at_something(_from)


func exit() -> void:
	naani.animator.stop_action()
	naani.look_at_something(null)


func physics_tick(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_from) or _time > _wait + _DASH_TIME:
		go(&"Follow")
		return
	var to_threat := naani.flat_to(_from.global_position)
	if _time < _wait:
		stand(delta, to_threat)
		return
	if _way.is_zero_approx():
		_way = _choose_way(to_threat.normalized())
		naani.animator.stop_action()
		Audio.sfx(&"naani_gasp", naani)
	move(_way * gait.sprint_speed, delta)


## To the side that is nearer to him.
func _choose_way(threat: Vector3) -> Vector3:
	var side := threat.cross(Vector3.UP)
	var him := naani.him()
	if him != null and side.dot(naani.flat_to(him.global_position)) < 0.0:
		side = -side
	return (side - threat * 0.35).normalized()
