class_name HoundPack
extends Node3D
## The mind that Night-Hounds share.
##
## They tell each other what they hear, spread out around their prey, take turns to attack, dare
## more with time, and break together when enough of them have fallen. Place one in a chapter with
## a [member size], or put hounds under it by hand.

## The last hound has fled or died.
signal broken
signal howled(at: Vector3)

## Loaded when needed: the scene knows this class too.
const _HOUND := "res://src/creatures/night_hound/night_hound.tscn"
const GROUP := &"hound_pack"
const _THOUGHTS_PER_SECOND := 8.0
## Seconds after a howl at which others answer.
const _ANSWER_DELAY := Vector2(0.7, 2.4)
## Metres an attacker with prey in view may be chosen from.
const _CHOICE_REACH := 13.0
## A hound the player looks at is this much likelier to be sent: score in metres.
const _SEEN_BONUS := 7.0
const _VIEW_ANGLE := 48.0
## The farthest a hound looks ahead along the ring, in radians.
const _ARC := 0.9

## Hounds to bring along at the start, besides those placed by hand.
@export_range(0, 8) var size := 3
@export var tuning: HoundTuning
## The way they patrol. Without one they wander around this place.
@export var route: Path3D
## Never flees. For set pieces.
@export var is_relentless := false
## Its howls bring others to the hunt. Off for one that no pack would have.
@export var calls_others := true
## Attacks allowed at once is always one; this stretches or shortens the pauses between them.
@export var patience := 1.0

var hounds: Array[NightHound] = []
## The one whose turn it is, or null.
var attacker: NightHound
var prey: Node3D
## From 0 (they keep off the fire) to 1 (they come in anyway).
var boldness := 0.0
## From 1 (sure of themselves) to 0 (they run).
var morale := 1.0

var _clock := ThinkClock.new(_THOUGHTS_PER_SECOND)
var _until_attack := 0.0
var _until_howl := 0.0
var _until_stray := 8.0
var _ring_angle := randf() * TAU
var _ring_way := 1.0 if randf() < 0.5 else -1.0
var _slots: Dictionary[NightHound, float] = {}
var _fire: LightSource3D
var _is_prey_seen := false
var _last_seen := Vector3.ZERO
var _is_broken := false


func _ready() -> void:
	add_to_group(GROUP)
	if tuning == null:
		tuning = load("res://data/tuning/creatures/night_hound.tres")
	for index in size:
		var hound: NightHound = (load(_HOUND) as PackedScene).instantiate()
		var angle := TAU * index / size + randf_range(-0.3, 0.3)
		hound.position = Vector3(sin(angle), 0.0, cos(angle)) * 2.6
		hound.rotation.y = randf() * TAU
		hound.pack = self
		add_child(hound)
		adopt(hound)
	for child in get_children():
		if child is NightHound:
			adopt(child as NightHound)


func _physics_process(delta: float) -> void:
	_until_attack -= delta
	_until_howl -= delta
	_until_stray -= delta
	_ring_angle += deg_to_rad(tuning.ring_turn) * _ring_way * delta
	var passed := _clock.advance(delta)
	if passed > 0.0 and not _is_broken:
		_think(passed)


func adopt(hound: NightHound) -> void:
	hound.pack = self
	if hound not in hounds:
		hounds.append(hound)
		hound.died.connect(_on_died)
		hound.departed.connect(_on_departed)


func living() -> int:
	return hounds.size()


func is_hunting() -> bool:
	return prey != null


## Where the pack believes the prey to be: where it is while one of them sees it, else where it
## was last noticed.
func prey_at() -> Vector3:
	return prey.global_position if _is_prey_seen else _last_seen


# --- What a hound asks its pack ---


## Where a roaming hound goes next.
func next_haunt(hound: NightHound) -> Vector3:
	var place := global_position
	if route != null and route.curve.point_count > 1:
		var curve := route.curve
		var at := curve.get_closest_offset(route.to_local(hound.global_position))
		var further := fposmod(at + randf_range(8.0, 16.0), curve.get_baked_length())
		place = route.to_global(curve.sample_baked(further))
		return place + _scatter(2.5)
	return place + _scatter(tuning.territory)


## Where a hunting hound should be: its place in the ring around the prey, or at the edge of
## the firelight that the prey sits in.
func place_for(hound: NightHound) -> Vector3:
	var center := _center()
	var offset := hound.global_position - center
	var bearing := atan2(offset.x, offset.z)
	# Always around the prey and never across it.
	var angle := _slots.get(hound, _ring_angle) as float
	angle = bearing + clampf(angle_difference(bearing, angle), -_ARC, _ARC)
	var spread := tuning.ring_spread * (0.5 * (hounds.find(hound) % 3) - 0.5)
	var radius := _fire_line() if _fire != null else tuning.ring_radius
	return center + Vector3(sin(angle), 0.0, cos(angle)) * (radius + spread)


## True while the fire that shelters the prey still holds them off.
func is_held_off() -> bool:
	return _fire != null and boldness < 1.0


func may_howl() -> bool:
	return _until_howl <= 0.0


## One hound has cried out: the pack and every hound in reach know where the prey is.
func howl(hound: NightHound) -> void:
	_until_howl = tuning.howl_rest
	howled.emit(hound.global_position)
	if not calls_others:
		return
	var at := hound.senses.last_known
	for other in get_tree().get_nodes_in_group(GROUP):
		var pack := other as HoundPack
		for friend in pack.hounds:
			if friend == hound or friend.is_dormant():
				continue
			var distance := friend.distance_to(hound.global_position)
			if distance < tuning.howl_reach:
				pack.answer(friend, at, randf_range(_ANSWER_DELAY.x, _ANSWER_DELAY.y))


## A hound of this pack answers a howl from far off and joins the hunt.
func answer(friend: NightHound, at: Vector3, delay: float) -> void:
	_until_howl = maxf(_until_howl, tuning.howl_rest * 0.5)
	await get_tree().create_timer(delay, false, true).timeout
	if is_instance_valid(friend) and friend.is_alive() and not _is_broken:
		friend.voice(&"hound_answer")
		friend.senses.alert(at, 1.0)


## The attacker is done, one way or another.
func end_turn(hound: NightHound) -> void:
	if attacker == hound:
		attacker = null
		_until_attack = randf_range(tuning.attack_gap.x, tuning.attack_gap.y) * patience
		if _fire != null:
			# One rush through the firelight costs them half their courage.
			boldness = 0.5


## Nobody of the pack attacks for this long.
func hold_back(seconds: float) -> void:
	_until_attack = maxf(_until_attack, seconds)


## Costs the pack some of its courage.
func shake(amount: float) -> void:
	if is_relentless:
		return
	morale -= amount
	if morale <= 0.0 and not _is_broken:
		_break()


# --- Thinking ---


func _think(passed: float) -> void:
	morale = minf(morale + tuning.courage * passed, 1.0)
	_choose_prey()
	_prefer_him()
	if prey == null:
		_slots.clear()
		return
	_share_senses()
	_look_for_fire(passed)
	_spread_out(passed)
	if attacker == null and _until_attack <= 0.0:
		_send_one()


func _choose_prey() -> void:
	prey = null
	_is_prey_seen = false
	for hound in hounds:
		if not hound.is_hunting() or not is_instance_valid(hound.senses.target):
			continue
		prey = hound.senses.target
		_is_prey_seen = hound.senses.is_target_visible
		_last_seen = hound.senses.last_known
		if _is_prey_seen:
			return


## Two who walk together are hunted as one, and he is the one they fear.
func _prefer_him() -> void:
	var her := prey as Naani
	var him := her.him() if her != null else null
	if him == null:
		return
	if her.global_position.distance_to(him.global_position) <= tuning.stray_distance:
		prey = him
		_last_seen = him.global_position


## Those who see the prey keep the others informed, so that the pack loses it together.
func _share_senses() -> void:
	if not _is_prey_seen:
		return
	var witness: NightHound = null
	for hound in hounds:
		if hound.is_hunting() and hound.senses.is_target_visible:
			witness = hound
			break
	for hound in hounds:
		if hound != witness and hound.is_hunting() and not hound.senses.is_target_visible:
			hound.senses.alert(witness.senses.last_known, 1.0)


func _look_for_fire(passed: float) -> void:
	_fire = null
	for node in get_tree().get_nodes_in_group(LightSource3D.GROUP):
		var light := node as LightSource3D
		if not light.shelters or light.current_strength() <= 0.0:
			continue
		if light.global_position.distance_to(prey_at()) < light.radius * 0.8:
			_fire = light
			break
	if _fire != null:
		boldness = minf(boldness + passed / tuning.boldness_time, 1.0)
	else:
		boldness = maxf(boldness - passed / tuning.boldness_time, 0.0)


func _center() -> Vector3:
	return _fire.global_position if _fire != null else prey_at()


func _fire_line() -> float:
	return _fire.radius * lerpf(tuning.fire_respect, tuning.fire_daring, boldness)


## Gives every hunting hound a direction from the prey, evenly spread, each the one nearest to
## where it already is.
func _spread_out(passed: float) -> void:
	var center := _center()
	var ring: Array[NightHound] = []
	for hound in hounds:
		if hound.is_hunting() and hound != attacker:
			ring.append(hound)
	if ring.is_empty():
		return
	var bearing := func(hound: NightHound) -> float:
		var offset := hound.global_position - center
		return fposmod(atan2(offset.x, offset.z) - _ring_angle, TAU)
	ring.sort_custom(
		func(a: NightHound, b: NightHound) -> bool: return bearing.call(a) < bearing.call(b)
	)
	for index in ring.size():
		var wanted := _ring_angle + TAU * (index + 0.5) / ring.size()
		var now := _slots.get(ring[index], wanted) as float
		var step := clampf(angle_difference(now, wanted), -1.2 * passed, 1.2 * passed)
		_slots[ring[index]] = now + step
	if randf() < 0.04 * passed:
		_ring_way = -_ring_way


## Picks the hound with the best chance, and gives those in the player's view the first turn:
## an attack should be seen coming.
func _send_one() -> void:
	if is_held_off() or not _is_prey_seen:
		return
	var best: NightHound = null
	var best_score := _CHOICE_REACH
	for hound in hounds:
		if not hound.is_hunting() or not hound.is_free():
			continue
		var score := hound.distance_to(prey.global_position)
		if score > _CHOICE_REACH or not hound.can_see(prey.global_position + Vector3.UP):
			continue
		if PlayerView.contains(hound, _VIEW_ANGLE):
			score -= _SEEN_BONUS
		if score < best_score:
			best = hound
			best_score = score
	if best != null:
		attacker = best
		best.attack(_victim_for(best))


## The prey, as a rule. But whoever strays from him is worth a try now and then.
func _victim_for(hound: NightHound) -> Node3D:
	if _until_stray > 0.0:
		return prey
	for node in get_tree().get_nodes_in_group(Bond.COMPANION_GROUP):
		var companion := node as Naani
		if companion == null or not companion.can_be_caught():
			continue
		var is_alone := (
			companion.global_position.distance_to(prey.global_position) > tuning.stray_distance
		)
		var is_near := hound.distance_to(companion.global_position) < _CHOICE_REACH
		if is_alone and is_near and randf() < tuning.stray_chance:
			_until_stray = tuning.stray_rest
			return companion
	return prey


func _break() -> void:
	_is_broken = true
	attacker = null
	prey = null
	for hound in hounds.duplicate() as Array[NightHound]:
		hound.run_away()
	broken.emit()


func _forget(hound: NightHound) -> void:
	hounds.erase(hound)
	_slots.erase(hound)
	if attacker == hound:
		end_turn(hound)


func _on_died(creature: Creature) -> void:
	_forget(creature as NightHound)
	shake(tuning.grief)
	if hounds.is_empty() and not _is_broken:
		_is_broken = true
		broken.emit()


func _on_departed(creature: Creature) -> void:
	_forget(creature as NightHound)


func _scatter(radius: float) -> Vector3:
	var out := sqrt(randf()) * radius
	return Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * out
