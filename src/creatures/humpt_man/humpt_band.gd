class_name HumptBand
extends Node3D
## The common mind of a few Humpt Men, three as a rule.
##
## They wait in the dark between lights. The band's nerve grows while nobody shines at them and
## nobody looks; then one throws, one rushes, and the others fetch whoever falls. In the gorge,
## [member light_gate] rules them: they stir only while the Fountain is low.

## Nobody is left who could fight.
signal scattered

const _MAN := "res://src/creatures/humpt_man/humpt_man.tscn"
const _THOUGHTS_PER_SECOND := 7.0

## Humpt Men to bring along at the start, besides those placed by hand.
@export_range(0, 6) var size := 3
@export var tuning: HumptTuning
## In the gorge: they move only while [member light_gate] is low.
@export var is_gated := false
## They never give up while one can stand. For set pieces.
@export var is_relentless := false

## How bright the Fountain burns, 0 to 1. The chapter sets it every frame.
var light_gate := 0.0
var men: Array[HumptMan] = []
var prey: Node3D
## From 0 (they keep off) to 1 (nothing holds them).
var nerve := 0.0

var _clock := ThinkClock.new(_THOUGHTS_PER_SECOND)
var _is_still := false
var _until_throw := 1.5
var _until_rush := 2.0
var _attacker: HumptMan
var _is_prey_seen := false
var _last_seen := Vector3.ZERO
var _is_scattered := false


func _ready() -> void:
	if tuning == null:
		tuning = load("res://data/tuning/creatures/humpt_man.tres")
	for index in size:
		var man: HumptMan = (load(_MAN) as PackedScene).instantiate()
		var angle := TAU * index / size + randf_range(-0.4, 0.4)
		man.position = Vector3(sin(angle), 0.0, cos(angle)) * 2.2
		man.rotation.y = randf() * TAU
		man.band = self
		add_child(man)
		adopt(man)


func _physics_process(delta: float) -> void:
	_until_throw -= delta
	_until_rush -= delta
	_mind_the_gate()
	var passed := _clock.advance(delta)
	if passed > 0.0 and not _is_scattered:
		_think(passed)


func adopt(man: HumptMan) -> void:
	man.band = self
	if man not in men:
		men.append(man)
		man.died.connect(_on_died)
		man.departed.connect(_on_departed)


## True while the Fountain's light turns them to stone.
func must_be_still() -> bool:
	return _is_still


func is_hunting() -> bool:
	return prey != null


## Where the band believes the prey to be.
func prey_at() -> Vector3:
	return prey.global_position if _is_prey_seen else _last_seen


func next_haunt() -> Vector3:
	var out := sqrt(randf()) * tuning.territory
	return global_position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * out


## The direction from which this one approaches, so that they come from several sides.
func side_of(man: HumptMan) -> Vector3:
	var offset := (man.global_position - prey_at()) * Vector3(1.0, 0.0, 1.0)
	var spread := 0.0
	for friend in men:
		if friend == man or not friend.is_alive():
			continue
		var other := (friend.global_position - prey_at()) * Vector3(1.0, 0.0, 1.0)
		var angle := offset.signed_angle_to(other, Vector3.UP)
		if absf(angle) < 0.9:
			spread -= signf(angle) * (0.9 - absf(angle))
	return offset.normalized().rotated(Vector3.UP, clampf(spread, -0.7, 0.7))


## The one who attacked is done.
func end_turn(man: HumptMan) -> void:
	if _attacker == man:
		_attacker = null


# --- Thinking ---


func _mind_the_gate() -> void:
	if not is_gated:
		_is_still = false
	elif light_gate > tuning.still_above:
		_is_still = true
	elif light_gate < tuning.stir_below:
		_is_still = false


func _think(passed: float) -> void:
	_choose_prey()
	if prey == null or _is_still:
		return
	_feel(passed)
	_fetch_the_fallen()
	if _is_prey_seen and _attacker == null:
		if nerve >= tuning.rush_nerve and _until_rush <= 0.0:
			_send_one_in()
		elif _until_throw <= 0.0:
			_have_one_throw()


func _choose_prey() -> void:
	prey = null
	_is_prey_seen = false
	for man in men:
		if not man.is_hunting() or not is_instance_valid(man.senses.target):
			continue
		prey = man.senses.target
		_is_prey_seen = man.senses.is_target_visible
		_last_seen = man.senses.last_known
		if _is_prey_seen:
			break
	if not _is_prey_seen:
		return
	# They grunt and point at each other.
	for man in men:
		if man.is_alive() and not man.senses.is_target_visible:
			if man.distance_to(_last_seen) < tuning.earshot:
				man.senses.alert(_last_seen, 1.0)


func _feel(passed: float) -> void:
	var is_shone_at := men.any(
		func(man: HumptMan) -> bool: return man.is_alive() and man.dazzle() > tuning.shuns_light
	)
	var gain := tuning.nerve_gain_chase if _is_prey_leaving() else tuning.nerve_gain
	nerve += (-tuning.nerve_loss if is_shone_at else gain) * passed
	nerve = clampf(nerve, 0.0, 1.0)


## True while he hurries away from the nearest of them.
func _is_prey_leaving() -> bool:
	var body := prey as CharacterBody3D
	var nearest := _nearest_free(INF)
	if body == null or nearest == null or body.velocity.length() < 2.5:
		return false
	return body.velocity.dot(prey.global_position - nearest.global_position) > 0.0


func _send_one_in() -> void:
	var best := _nearest_free(tuning.rush_range)
	if best == null:
		return
	_until_rush = randf_range(tuning.rush_gap.x, tuning.rush_gap.y)
	_attacker = best
	best.rush(prey)


func _have_one_throw() -> void:
	for man in men:
		if not man.is_free() or man.dazzle() > tuning.dazzled_at:
			continue
		var distance := man.distance_to(prey.global_position)
		if distance < tuning.throw_range.x or distance > tuning.throw_range.y:
			continue
		if man.can_see(prey.global_position + Vector3.UP * 1.2):
			_until_throw = randf_range(tuning.throw_gap.x, tuning.throw_gap.y)
			_attacker = man
			man.throw_at(prey)
			return


func _fetch_the_fallen() -> void:
	for fallen in men:
		if not fallen.states.is_in(&"Down") or fallen.bearer != null:
			continue
		var friend := _nearest_free(tuning.drag_reach, fallen.global_position)
		if friend != null:
			fallen.bearer = friend
			friend.fetch(fallen)


## The free one nearest to a point (the prey if none is given) within reach.
func _nearest_free(reach: float, point: Vector3 = prey_at()) -> HumptMan:
	var best: HumptMan = null
	var best_distance := reach
	for man in men:
		var distance := man.distance_to(point)
		if man.is_free() and distance < best_distance:
			best = man
			best_distance = distance
	return best


func _living() -> int:
	return men.filter(func(man: HumptMan) -> bool: return man.is_alive()).size()


func _on_died(creature: Creature) -> void:
	end_turn(creature as HumptMan)
	if _living() == 0:
		_scatter()


func _on_departed(creature: Creature) -> void:
	men.erase(creature as HumptMan)
	if _living() <= 1 and not is_relentless:
		for man in men.duplicate() as Array[HumptMan]:
			man.leave()
		_scatter()


func _scatter() -> void:
	if not _is_scattered:
		_is_scattered = true
		prey = null
		scattered.emit()
