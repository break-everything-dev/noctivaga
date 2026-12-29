# gdlint: disable=max-public-methods
# (This is a front door: many short methods, no work of its own.)
class_name Player
extends CharacterBody3D
## The Wanderer. This class is the front door for chapters, creatures and the companion; the work
## is done by its parts, each of which knows only its own trade.

signal hand_taken(companion: Node3D)
signal hand_dropped
signal picked_up(burden: Node3D)
signal put_down_burden(burden: Node3D)

enum Stance { STAND, CROUCH }

const GROUP := &"player"
## A stick pushed less than this asks for nothing.
const _HARDLY := 0.12

@export var tuning: PlayerTuning

var stance := Stance.STAND
## The most he hurries, as a share of a stick pushed all the way. Below 0.6 he walks, whatever the
## player does; chapters use it where running would be out of place.
var pace := 1.0

var _kept_pace := 0.0

var _locks: Dictionary[StringName, int] = {}
var _look_locks: Dictionary[StringName, int] = {}

@onready var input: PlayerInput = %Input
@onready var locomotion: Locomotion = %Locomotion
@onready var states: StateMachine = %States
@onready var animator: PlayerAnimator = %Animator
@onready var camera: CameraRig = %CameraRig
@onready var diskos: Diskos = %Diskos
@onready var hearing: NightHearing = %NightHearing
@onready var stamina: Stamina = %Stamina
@onready var vigour: Vigour = %Vigour
@onready var bond: Bond = %Bond
@onready var reach: Reach = %Reach
@onready var pull: Pull = %Pull
@onready var stones: StoneThrower = %StoneThrower
@onready var footsteps: Footsteps = %Footsteps
@onready var murmurs: Murmurs = %Murmurs
@onready var hunters: Hunters = %Hunters
@onready var tension: Tension = %Tension
@onready var _perceptible: Perceptible = %Perceptible


func _ready() -> void:
	add_to_group(GROUP)
	input.buffer_time = tuning.buffer_time
	locomotion.setup(self, tuning, ((%Collision as BodyShape).shape as CapsuleShape3D).radius)
	vigour.damaged.connect(_on_damaged)
	Events.player_destroyed.connect(_on_destroyed)
	Events.player_ready.emit(self)


# --- Control ---


## Takes the controls away for a reason. Locks are counted: the controls come back when every
## reason has been unlocked as often as it was locked.
func lock(reason: StringName, may_look: bool = false) -> void:
	var locks := _look_locks if may_look else _locks
	locks[reason] = locks.get(reason, 0) + 1
	_apply_locks()


func unlock(reason: StringName) -> void:
	for locks: Dictionary[StringName, int] in [_locks, _look_locks]:
		if locks.has(reason):
			locks[reason] -= 1
			if locks[reason] <= 0:
				locks.erase(reason)
			break
	_apply_locks()


## Gives or takes a single ability by its action name, such as [code]&"sprint"[/code] in the
## meadow. It lasts until changed, or until the next chapter or retry.
func allow(action: StringName, allowed: bool) -> void:
	input.set_allowed(action, allowed)


## Changes what he wears, see [method PlayerAnimator.dress].
func dress(clothes: StringName) -> void:
	animator.dress(clothes)


## Puts the Diskos into his hand or takes it away, with everything he does with it.
func arm(armed: bool) -> void:
	diskos.spin(false)
	diskos.visible = armed
	allow(&"strike", armed)
	allow(&"spin", armed)


func is_locked() -> bool:
	return not (_locks.is_empty() and _look_locks.is_empty())


## Walks to a point by himself and returns on arrival (or when blocked for good).
func walk_to(point: Vector3, speed: float = 1.6) -> void:
	states.travel(&"Scripted", {"point": point, "speed": speed})
	var state := states.current as PlayerScriptedState
	await state.arrived


## Puts him somewhere at once, facing the way the transform faces (-Z).
func place_at(where: Transform3D) -> void:
	global_position = where.origin
	rotation = Vector3(0.0, where.basis.get_euler().y, 0.0)
	locomotion.halt()
	camera.snap_behind()
	reset_physics_interpolation()
	if states.current != null:
		states.travel(&"Move")


## Back to where he last stood firmly, for those who play without being harmed.
func return_to_safe_ground() -> void:
	place_at(locomotion.safe_ground)


## Plays a full-body animation until it ends, or until the next one if it loops.
func play_animation(animation: StringName) -> void:
	states.travel(&"Act", {"animation": animation})


## Sits down, for a fire-hole. Any movement stands him up again unless he is locked.
func rest() -> void:
	states.travel(&"Rest")


# --- What the Land can know about him ---


## How lit he is, from 0 to 1.
func exposure() -> float:
	return _perceptible.exposure()


## Metres at which his movement can be heard at this moment.
func noise_radius() -> float:
	return footsteps.noise_radius()


func is_listening() -> bool:
	return hearing.is_active()


func set_stance(new_stance: Stance) -> void:
	stance = new_stance
	(%Collision as BodyShape).set_crouched(stance == Stance.CROUCH)


# --- Company ---


## Lifts someone. He walks slowly and strikes with one hand until [method put_down].
func carry(burden: Node3D) -> void:
	bond.carry(burden)


func put_down() -> void:
	bond.put_down()


func take_hand(companion: Node3D) -> void:
	bond.take_hand(companion)


func drop_hand() -> void:
	bond.drop_hand()


# --- The House ---


## Fear from 0 to 1: the breath shortens, the view narrows.
func set_dread(amount: float) -> void:
	pull.set_dread(amount)


## Draws his steps and his eyes in a direction. Strength 1 can just be resisted.
func set_pull(direction: Vector3, strength: float) -> void:
	pull.set_pull(direction, strength)


## Turns his head towards something while the body carries on; null lets go.
func head_look(target: Node3D) -> void:
	animator.look_at(target)


## Direction the player asks for, on the ground and relative to the camera, length 0 to 1.
func wish() -> Vector3:
	var stick := input.move()
	var asked := Vector3(stick.x, 0.0, stick.y).rotated(Vector3.UP, camera.yaw())
	if _kept_pace > 0.0 and asked.length() > _HARDLY:
		var push := _kept_pace / tuning.walk_speed * tuning.jog_threshold
		return pull.bend(asked.normalized() * minf(push, tuning.jog_threshold * 0.99))
	return pull.bend(asked.limit_length(pace))


## Walks at the speed of somebody else, in metres per second, however far the stick is pushed; he
## can still stand. 0 lets him go at his own.
func keep_pace(speed: float) -> void:
	_kept_pace = speed


## A burdened man does not reel: she would fall.
func _on_damaged(info: DamageInfo) -> void:
	if info.stagger > 0.0 and not bond.is_carrying() and not vigour.is_depleted():
		states.travel(&"Hurt", {"info": info})


func _on_destroyed(_cause: StringName) -> void:
	states.travel(&"Destroyed")


func _apply_locks() -> void:
	input.set_blocked(is_locked(), _locks.is_empty())
