class_name SilentGraspState
extends SilentState
## The shroud opens and reaches. There is time to step away, more than it feels like: it hardly
## moves meanwhile, unless its prey runs, for then it keeps up. Whoever is still there when it
## closes is Destroyed.

## Share of its reach at which it stays while somebody runs from it.
const _KEEPS_AT := 0.7
## Metres per second it adds for each metre it is behind that.
const _CLOSES_UP := 2.5

var _prey: Node3D
var _seconds := 0.0


func enter(message: Dictionary = {}) -> void:
	_prey = message.get("prey") as Node3D
	_seconds = tuning.grasp_time * Balance.tell_time()
	silent.quarry = _prey
	# It makes room for everybody but the one it is about to take.
	silent.mover.agent.avoidance_enabled = false
	silent.announce(_seconds)
	silent.voice(&"silent_reach")
	silent.animator.play_blow(&"reach", _seconds, tuning.pause_after)


func exit() -> void:
	silent.quarry = null
	silent.mover.agent.avoidance_enabled = true
	silent.animator.stop_action()


func physics_tick(delta: float) -> void:
	if not is_instance_valid(_prey):
		go(&"Glide")
		return
	var to_prey := silent.offset_to(_prey.global_position)
	var is_rushing := silent.is_rushing()
	var velocity := to_prey.normalized() * tuning.grasp_speed
	if is_rushing:
		# Along with him and not into him: it would glide past and have to turn.
		var gap := to_prey.length() - tuning.grasp_range * _KEEPS_AT
		velocity = silent.senses.target_velocity + to_prey.normalized() * gap * _CLOSES_UP
		velocity = Vector3(velocity.x, 0.0, velocity.z).limit_length(silent.find_pace())
	silent.mover.sidle(velocity, to_prey, delta)
	if to_prey.length() > (tuning.rush_escape_range if is_rushing else tuning.escape_range):
		go(&"Approach", {"rest": tuning.pause_after})
	elif silent.state_time >= _seconds:
		_close(_prey)


func _close(prey: Node3D) -> void:
	silent.closed_on.emit(prey)
	if prey.is_in_group(Player.GROUP):
		# The assist that keeps blows from hurting holds here too.
		if Balance.damage_taken() > 0.0:
			Game.destroyed(SilentOne.CAUSE)
	elif prey.has_method(&"seize"):
		prey.call(&"seize", silent)
	go(&"Approach", {"rest": tuning.pause_after * 2.0})
