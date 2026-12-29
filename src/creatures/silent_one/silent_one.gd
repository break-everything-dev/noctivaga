class_name SilentOne
extends Creature
## A Silent One: three metres of grey shroud that glides along a way of its own and cannot be
## killed. It notices light, the Word and running, in that order.
##
## Where it is, there is no sound. It is never in a hurry.

## The reach has closed and whoever was in it is taken.
signal closed_on(prey: Node3D)

const CAUSE := &"silent_one"
const _PRESENCE_INTERVAL := 0.2

## The way it walks. Without one it stands where it was placed.
@export var route: Path3D
## Walks the route in a circle instead of to and fro.
@export var goes_round := false

var _until_presence := randf() * _PRESENCE_INTERVAL
var _until_remark := 0.0

@onready var _tuning := tuning as SilentTuning


func _physics_process(delta: float) -> void:
	super(delta)
	_until_remark -= delta
	_until_presence -= delta
	if _until_presence <= 0.0:
		_until_presence = _PRESENCE_INTERVAL
		_empty_the_air()


func _exit_tree() -> void:
	Unease.lift(self)


## True if it knows for certain where to go: towards a light or a runner.
func is_certain() -> bool:
	if not senses.is_target_visible or senses.target == null:
		return false
	var is_lit := LightField.exposure_at(senses.target.global_position + Vector3.UP * 1.2) > 0.5
	return is_lit or senses.is_target_running


## True while it goes for somebody who runs.
func is_rushing() -> bool:
	return is_certain() and senses.is_target_running


## The pace at which it goes for its prey: slow, less slow towards a light, terrible after a
## runner.
func find_pace() -> float:
	var pace := _tuning.certain_speed if is_certain() else _tuning.approach_speed
	if is_rushing():
		pace = _tuning.rush_speed
	# It also takes that strength to stop again.
	var is_fast := maxf(pace, mover.speed()) > _tuning.certain_speed * 1.1
	mover.urgency = _tuning.rush_urgency if is_fast else 1.0
	return pace


## Sound leaves the world as it comes near.
func _empty_the_air() -> void:
	var player := wanderer()
	if player == null:
		return
	var distance := distance_to(player.global_position)
	if distance > _tuning.hush_from * 1.1 and not is_rushing():
		Unease.lift(self)
		return
	var nearness := smoothstep(_tuning.hush_from, _tuning.hush_full, distance)
	var dread := nearness * nearness * _tuning.dread_most
	if states.is_in(&"Grasp"):
		dread = 1.0
	elif states.is_in(&"Approach") and is_rushing():
		dread = maxf(dread, _tuning.dread_hunted)
	Unease.report(self, nearness * _tuning.hush_most, dread)
	if distance < _tuning.remark_range and _until_remark <= 0.0 and not player.is_locked():
		if Speech.bark(&"silent_near", player):
			_until_remark = _tuning.remark_rest


func _on_awareness_changed(state: Senses.Awareness) -> void:
	if states.is_in(&"Glide") and state != Senses.Awareness.UNAWARE:
		if state != Senses.Awareness.RETURNING:
			states.travel(&"Regard")
