class_name PlayerStrikeState
extends PlayerState
## Blows of the Diskos. Tapping chains up to three; holding the button gathers the Roar.
##
## The [Diskos] keeps the time of each blow; this state moves the body to it.

## Turning speed towards the target while drawing back, relative to walking.
const _AIM_QUICKNESS := 1.6
const _MOMENTUM_KEPT := 0.7
## How fast it fades, in m/s2.
const _MOMENTUM_FADE := 14.0

var _held_for := 0.0
var _direction := Vector3.ZERO
var _lunged := 0.0
## What is left of the run he struck from. Without it every blow would begin with a dead stop.
var _momentum := 0.0


func enter(_message: Dictionary = {}) -> void:
	player.set_stance(Player.Stance.STAND)
	_begin_blow()
	_momentum = maxf(player.locomotion.flat_velocity.dot(_direction), 0.0) * _MOMENTUM_KEPT


func exit() -> void:
	player.diskos.break_off()


func physics_tick(delta: float) -> void:
	var diskos := player.diskos
	_held_for = _held_for + delta if player.input.is_held(&"strike") else 0.0
	if diskos.attack.is_drawing_back():
		_aim()
		if _wants_roar():
			go(&"Roar")
			return
		diskos.attack.is_held = player.input.is_held(&"strike")
	player.locomotion.face(_direction, delta, _AIM_QUICKNESS)
	player.locomotion.glide(_lunge_velocity(delta), delta)
	if diskos.attack.can_cancel() and player.input.has_recent(&"dodge") and can_dodge():
		player.input.take(&"dodge")
		go(&"Dodge")
	elif diskos.attack.can_chain() and player.input.take(&"strike"):
		_begin_blow()
	elif (
		diskos.attack.can_cancel() and player.wish().length() > 0.1 and diskos.attack.is_settling()
	):
		go(&"Move")
	elif diskos.attack.is_over():
		go(&"Move")
	else:
		check_fall()


func _begin_blow() -> void:
	_held_for = 0.0
	_lunged = 0.0
	_aim()
	player.diskos.one_handed = player.bond.is_carrying()
	player.diskos.strike()
	var blow := player.diskos.attack.blow
	player.animator.play(blow.animation, blow.duration())


## Holding the button only means the Roar on the first blow and with charge to spare.
func _wants_roar() -> bool:
	return (
		_held_for >= tuning.roar_hold_time
		and not player.bond.is_carrying()
		and player.diskos.can_roar()
	)


## Picks the direction of the blow: the nearest foe roughly where the player points, else that way.
func _aim() -> void:
	var wish := player.wish()
	var asked := wish.normalized() if wish.length() > 0.1 else -player.global_basis.z
	_direction = player.diskos.assist_aim(asked)


## Steps into the blow while it swings, but never through whoever is being struck.
func _lunge_velocity(delta: float) -> Vector3:
	var blow := player.diskos.attack.blow
	var share := player.diskos.attack.lunge_share()
	var step := maxf(blow.lunge * share - _lunged, 0.0)
	_lunged += step
	_momentum = move_toward(_momentum, 0.0, _MOMENTUM_FADE * delta)
	if player.diskos.is_foe_close():
		return Vector3.ZERO
	return _direction * maxf(step / delta, _momentum)
