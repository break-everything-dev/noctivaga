class_name Creature
extends CharacterBody3D
## Anything that lives in the dark: a body with senses, a mind made of states, and a voice.
##
## Chapters place creatures and may direct them ([method walk_to], [method place_at],
## [method play_animation], [method set_dormant]). Everything else they decide by themselves.

signal died(creature: Creature)
## It ran away or was carried off, and will not come back.
signal departed(creature: Creature)

const GROUP := &"creature"
## How much less often far and peaceful creatures think.
const _LAZY := 4.0
## Metres above and below a place within which it looks for ground. Little above, or a creature
## under a roof would end up on it.
const _SETTLE := Vector2(2.2, 14.0)

## What it is, as Naani names it: hound, humpt, silent or giant.
@export var kind: StringName = &""
@export var tuning: CreatureTuning
## What the retry screen says about it: [code]destroyed.<this>[/code] in the texts.
@export var destroys_as: StringName = &"generic"

## Whom its present attack is meant for, or null.
var quarry: Node3D
## Seconds since the current state was entered.
var state_time := 0.0
## Where it was placed, to come back to.
var home := Transform3D.IDENTITY

var _clock: ThinkClock
var _is_settled := false
var _glares_for := 0.0

@onready var senses: Senses = %Senses
@onready var mover: CreatureMover = %Mover
@onready var animator: CreatureAnimator = %Animator
@onready var states: StateMachine = %States
## Null for what cannot be killed.
@onready var health := get_node_or_null(^"%Health") as Health
## Null for what cannot even be struck.
@onready var hurtbox := get_node_or_null(^"%Hurtbox") as Hurtbox


func _ready() -> void:
	add_to_group(GROUP)
	home = global_transform
	set_solid(true)
	_clock = ThinkClock.new(tuning.thoughts_per_second)
	mover.setup(self, tuning)
	animator.setup(mover, tuning)
	states.changed.connect(_on_state_changed)
	senses.state_changed.connect(_on_awareness_changed)
	if hurtbox != null:
		hurtbox.struck.connect(_on_struck)
	if health != null:
		health.depleted.connect(_on_depleted)


func _physics_process(delta: float) -> void:
	if not _is_settled:
		_settle()
	state_time += delta
	if _glares_for > 0.0:
		_glares_for -= delta
		if _glares_for <= 0.0:
			animator.glare = 1.0
	# The dead no longer think, so somebody has to say it for them.
	animator.is_close = animator.is_close and is_alive()
	animator.pose(delta)
	var passed := _clock.advance(delta)
	if passed > 0.0:
		_clock.laziness = _LAZY if _is_out_of_the_way() else 1.0
		think(passed)


## About ten times a second. Overrides call [code]super(passed)[/code] last.
func think(passed: float) -> void:
	# What it noticed while its mind was elsewhere must not go unanswered.
	if states.current == states.initial and senses.state != Senses.Awareness.UNAWARE:
		_on_awareness_changed(senses.state)
	var him := wanderer()
	var is_near := him != null and distance_to(him.global_position) < tuning.outline_range
	animator.is_close = is_near and is_alive()
	var state := states.current as CreatureState
	if state != null:
		state.think(passed)


func is_alive() -> bool:
	return health == null or not health.is_depleted()


## True while it hunts and could attack.
func is_hunting() -> bool:
	return is_alive() and senses.state == Senses.Awareness.HUNTING


## Tells everyone that a blow will land in [param seconds]. Without this nothing may hurt.
## Its eyes flare until the blow falls, so that it can be seen coming in complete darkness.
func announce(seconds: float) -> void:
	animator.glare = tuning.tell_glare
	_glares_for = seconds
	Events.attack_telegraphed.emit(self, seconds)


## Lays hold of someone it has caught and keeps them there until it is struck.
func hold(victim: Node3D) -> void:
	states.travel(&"Hold", {"victim": victim})


## Lets go by itself.
func release_hold() -> void:
	if states.is_in(&"Hold"):
		states.travel(states.initial.name)


## Makes a sound at its mouth.
func voice(sound: StringName, gain_db: float = 0.0) -> void:
	Audio.sfx(sound, senses.global_position, gain_db)


## Whether bodies bump into it. Off, only the world stops it.
func set_solid(on: bool) -> void:
	collision_layer = Layers.CREATURE if on else 0
	collision_mask = Layers.WORLD | (Layers.PLAYER | Layers.CREATURE if on else 0)


# --- For chapters ---


## Puts it to sleep, out of sight and out of the way, until a scene needs it.
func set_dormant(on: bool) -> void:
	visible = not on
	process_mode = PROCESS_MODE_DISABLED if on else PROCESS_MODE_INHERIT
	if not on:
		senses.forget()


func is_dormant() -> bool:
	return process_mode == PROCESS_MODE_DISABLED


func place_at(where: Transform3D) -> void:
	global_position = where.origin
	mover.halt(where.basis.get_euler().y)
	reset_physics_interpolation()


## Walks to a point and returns on arrival. It keeps its mind to itself meanwhile.
func walk_to(point: Vector3, speed: float = -1.0) -> void:
	var pace := speed if speed > 0.0 else tuning.walk_speed
	states.travel(&"Act", {"point": point, "speed": pace})
	await (states.current as CreatureActState).finished


## Plays an animation until it ends; a looping one until [method release].
func play_animation(animation: StringName) -> void:
	states.travel(&"Act", {"animation": animation})


## Gives it back its own mind after a scene.
func release() -> void:
	if states.is_in(&"Act"):
		states.travel(states.initial.name)


# --- For the mind ---


func wanderer() -> Player:
	return get_tree().get_first_node_in_group(Player.GROUP) as Player


## Flat offset from here to a point.
func offset_to(point: Vector3) -> Vector3:
	return (point - global_position) * Vector3(1.0, 0.0, 1.0)


func distance_to(point: Vector3) -> float:
	return offset_to(point).length()


## The ground under or a little above a point, or the point itself where there is none.
func ground_below(point: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * _SETTLE.x, point + Vector3.DOWN * _SETTLE.y, Layers.WORLD
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] as Vector3 if not hit.is_empty() else point


## True if nothing solid is between its eyes and a point.
func can_see(point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(senses.global_position, point, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Finds the ground on the first tick, so that placing a creature roughly is good enough.
func _settle() -> void:
	_is_settled = true
	global_position = ground_below(global_position)
	reset_physics_interpolation()


func _is_out_of_the_way() -> bool:
	if senses.state != Senses.Awareness.UNAWARE:
		return false
	var player := wanderer()
	return player != null and distance_to(player.global_position) > tuning.far_away


func _on_state_changed(_from: StringName, _to: StringName) -> void:
	state_time = 0.0


## Overridden by kinds that act on it at once instead of at the next thought.
func _on_awareness_changed(_state: Senses.Awareness) -> void:
	pass


func _on_struck(_info: DamageInfo) -> void:
	pass


func _on_depleted(_info: DamageInfo) -> void:
	died.emit(self)
