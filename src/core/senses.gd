class_name Senses
extends Node3D
## Eyes and ears of a creature, and how sure it is of what they tell it.
##
## Place it at the head, facing the way the creature looks (-Z). It fills an awareness meter from
## what it sees and hears and turns that into one of five states. It decides nothing: what to do
## about it is the business of the creature's own states.

signal state_changed(state: Awareness)
## Something was heard, even if it was not enough to change the state.
signal heard(at: Vector3, strength: float)

enum Awareness { UNAWARE, UNEASY, SEEKING, HUNTING, RETURNING }

## Looking ten times a second is plenty and keeps the ray count low.
const _LOOK_INTERVAL := 0.1
## Exposure from which [member SensesProfile.light_range] applies.
const _BRIGHT := 0.6
## Returning creatures are still wary.
const _WARY_FACTOR := 1.6

@export var profile: SensesProfile
## The creature itself; its own noises are ignored. Defaults to the scene owner.
@export var body: Node3D

## From 0 (nothing) to 1 (certain).
var awareness := 0.0
var state := Awareness.UNAWARE
## Whoever it noticed last. Null until then.
var target: Node3D
## Where the last sign of the target was: the place to search.
var last_known := Vector3.ZERO
## True while the target is in view.
var is_target_visible := false
## True while the target gives itself away by running, see [method feels_running].
var is_target_running := false
## How the target moves over the ground, as it was last perceived.
var target_velocity := Vector3.ZERO

var _until_look := randf() * _LOOK_INTERVAL
var _since_sign := INF
var _returning_for := 0.0


func _ready() -> void:
	if body == null:
		body = owner as Node3D
	if profile == null:
		profile = SensesProfile.new()
	Events.noise_made.connect(_on_noise_made)
	Events.word_sent.connect(_on_word_sent)


func _physics_process(delta: float) -> void:
	_since_sign += delta
	if state == Awareness.RETURNING:
		_returning_for += delta
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look += _LOOK_INTERVAL
		_look(_LOOK_INTERVAL)
	_update_state()


## Raises awareness from outside, for example when a companion howls.
func alert(at: Vector3, amount: float) -> void:
	last_known = at
	_since_sign = 0.0
	awareness = clampf(awareness + amount, 0.0, 1.0)
	_update_state()


## Drops everything at once, for example after a retry or when a scene needs calm.
func forget() -> void:
	awareness = 0.0
	target = null
	is_target_visible = false
	_since_sign = INF
	_enter(Awareness.UNAWARE)


## How well [param who] can be seen right now, from 0 to 1.
func sight_of(who: Perceptible) -> float:
	if feels_running(who):
		return 1.0
	var offset := who.global_position - global_position
	var distance := offset.length()
	if distance <= profile.touch_range:
		return 1.0
	var exposure := who.exposure()
	var in_cone := _is_in_cone(offset)
	var glares := exposure >= _BRIGHT and distance < profile.light_range
	if not (in_cone and distance < profile.sight_range) and not glares:
		return 0.0
	if not _has_line_to(who):
		return 0.0
	if glares:
		return 1.0
	var nearness := 1.0 - distance / profile.sight_range
	var clarity := nearness * lerpf(profile.sight_in_dark, 1.0, exposure) * who.profile
	return clarity if clarity >= profile.faintest else 0.0


## True if [param who] gives himself away by running, which no dark and no hill can hide. Who is
## already hunted has to do more than fall into a jog: walk, creep or stand.
func feels_running(who: Perceptible) -> bool:
	if profile.running_range <= 0.0:
		return false
	var pace := profile.hunted_pace if state == Awareness.HUNTING else who.running_from
	var reach := profile.running_range * Balance.detection_speed()
	return who.speed() > pace and global_position.distance_to(who.global_position) < reach


func _look(delta: float) -> void:
	var best := 0.0
	var seen: Perceptible = null
	for node in get_tree().get_nodes_in_group(Perceptible.GROUP):
		var who := node as Perceptible
		var clarity := sight_of(who)
		if clarity > best:
			best = clarity
			seen = who
	is_target_visible = seen != null
	is_target_running = seen != null and feels_running(seen)
	if seen == null:
		if state != Awareness.HUNTING:
			awareness = maxf(awareness - profile.forgetting * delta, 0.0)
		return
	target = seen.body
	last_known = target.global_position
	target_velocity = seen.velocity()
	_since_sign = 0.0
	var gain := profile.sight_gain * best * _eagerness(seen)
	awareness = 1.0 if feels_running(seen) else minf(awareness + gain * delta, 1.0)


func _is_in_cone(offset: Vector3) -> bool:
	var forward := -global_basis.z
	return forward.angle_to(offset) <= deg_to_rad(profile.sight_angle * 0.5)


func _has_line_to(who: Perceptible) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		global_position, who.global_position, Layers.WORLD
	)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _eagerness(who: Perceptible) -> float:
	var factor := Balance.detection_speed()
	if who.is_running():
		factor *= profile.running_factor
	if state == Awareness.RETURNING:
		factor *= _WARY_FACTOR
	return factor


func _on_noise_made(at: Vector3, radius: float, source: Node) -> void:
	if not can_process():
		return  # asleep until its scene begins; signals reach even those who stand still
	if source == body or (source != null and source.is_in_group(&"creature")):
		return
	var reach := radius * profile.hearing
	var distance := global_position.distance_to(at)
	if distance < reach:
		_hear(at, 1.0 - distance / reach, source)


func _on_word_sent(at: Vector3, _true_word: bool, source: Node) -> void:
	if not can_process():
		return
	var distance := global_position.distance_to(at)
	if distance < profile.word_range:
		_hear(at, 1.0 - 0.5 * distance / profile.word_range, source)


func _hear(at: Vector3, strength: float, source: Node) -> void:
	# A creature that a chapter has put to sleep still receives signals, and must not act on them.
	if not can_process():
		return
	if source is Node3D and source.is_in_group(&"player"):
		target = source
	alert(at, strength * profile.noise_gain * Balance.detection_speed())
	heard.emit(at, strength)


func _update_state() -> void:
	match state:
		Awareness.HUNTING:
			if _since_sign > profile.lose_after:
				awareness = 0.0
				_enter(Awareness.RETURNING)
		Awareness.RETURNING:
			if awareness >= profile.seeking_at:
				_enter(_state_for(awareness))
			elif _returning_for > profile.return_time:
				_enter(Awareness.UNAWARE)
		_:
			_enter(_state_for(awareness))


func _state_for(amount: float) -> Awareness:
	if amount >= 1.0:
		return Awareness.HUNTING
	if amount >= profile.seeking_at:
		return Awareness.SEEKING
	return Awareness.UNEASY if amount >= profile.uneasy_at else Awareness.UNAWARE


func _enter(next: Awareness) -> void:
	if next == state:
		return
	state = next
	_returning_for = 0.0
	state_changed.emit(state)
	Events.awareness_changed.emit(body, state)
