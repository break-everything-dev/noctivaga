class_name NaaniRestState
extends NaaniState
## By the fire with him: she sits down at his left and gets warm on both sides.

const _BESIDE := 0.95
const _ARRIVED := 0.25
const _PATIENCE := 5.0
const _STAND_TIME := 1.0

var _is_seated := false
var _rising_for := -1.0
var _fire := Vector3.ZERO
var _waited := 0.0


func enter(_message: Dictionary = {}) -> void:
	naani.set_crouched(false)
	_is_seated = false
	_rising_for = -1.0
	_waited = 0.0
	_fire = _find_fire()


func exit() -> void:
	naani.animator.stop_action()


func physics_tick(delta: float) -> void:
	var him := naani.him()
	if _rising_for >= 0.0:
		_rising_for += delta
		stand(delta)
		if _rising_for >= _STAND_TIME:
			go(&"Follow")
		return
	if him == null or not him.states.is_in(&"Rest"):
		_get_up()
		return
	if naani.ears.nearest_hunter() != null:
		_get_up()
		return
	var to_fire := naani.flat_to(_fire)
	if _is_seated:
		stand(delta, to_fire)
		return
	var place := him.global_position - him.global_basis.x * _BESIDE
	var offset := naani.flat_to(place)
	if offset.length() > _ARRIVED and machine.current == self and _patience_left(delta):
		move(offset.normalized() * minf(offset.length() * 2.0 + 0.4, gait.walk_speed), delta)
	else:
		_is_seated = true
		naani.animator.play(&"sit")


func _patience_left(delta: float) -> bool:
	_waited += delta
	return _waited < _PATIENCE


func _get_up() -> void:
	if _is_seated:
		_rising_for = 0.0
		naani.animator.play(&"stand_up", _STAND_TIME)
	else:
		go(&"Follow")


## The fire they sit at, or whatever is in front of him.
func _find_fire() -> Vector3:
	var him := naani.him()
	var best := naani.global_position - naani.global_basis.z
	if him != null:
		best = him.global_position - him.global_basis.z * 2.0
	var best_distance := 7.0
	for node in get_tree().get_nodes_in_group(LightSource3D.GROUP):
		var light := node as LightSource3D
		var distance := light.global_position.distance_to(naani.global_position)
		if light.shelters and distance < best_distance:
			best = light.global_position
			best_distance = distance
	return best
