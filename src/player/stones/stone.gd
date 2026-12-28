class_name Stone
extends RigidBody3D
## A thrown stone. Where it strikes, the Land hears it, and so does he.

const _LIFETIME := 9.0
## Contacts softer than this make no sound of their own.
const _LEAST_IMPACT := 0.9
const _BETWEEN_BOUNCES := 0.12

var tuning: StoneTuning
var thrower: Node3D

var _age := 0.0
var _bounces := 0
var _last_bounce := -1.0


func _ready() -> void:
	collision_layer = Layers.THROWN
	collision_mask = Layers.WORLD | Layers.CREATURE
	contact_monitor = true
	max_contacts_reported = 2
	continuous_cd = true


func _physics_process(delta: float) -> void:
	_age += delta
	if _bounces == 0 and _age >= tuning.lost_after:
		lose()
	elif _age >= _LIFETIME:
		queue_free()


## It fell where there is nothing to land on. The silence is the message.
func lose() -> void:
	if not is_queued_for_deletion():
		Events.stone_lost.emit(global_position)
		queue_free()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if state.get_contact_count() == 0 or _bounces >= tuning.bounces:
		return
	if _age - _last_bounce < _BETWEEN_BOUNCES and _bounces > 0:
		return
	var push := absf(state.linear_velocity.dot(state.get_contact_local_normal(0)))
	push = maxf(push, state.get_contact_impulse(0).length() / mass)
	if push >= _LEAST_IMPACT:
		var ground := state.get_contact_collider_object(0) as CollisionObject3D
		_clatter.call_deferred(state.get_contact_collider_position(0), ground)
		_last_bounce = _age


func _clatter(at: Vector3, ground: CollisionObject3D) -> void:
	var loudness := pow(tuning.bounce_loudness, _bounces)
	var radius := tuning.clatter * loudness
	_bounces += 1
	Audio.sfx(StringName("stone_%s" % Surface.of(ground, at)), at, linear_to_db(loudness))
	# The stone is the source and not the thrower: it is meant to draw attention away from him.
	Events.noise_made.emit(at, radius, self)
	Events.stone_landed.emit(at, radius)
