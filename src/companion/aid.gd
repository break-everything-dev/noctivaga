class_name Aid
extends Node
## Naani's stones. One every so often, and always when it counts: to break off a blow at him that
## he cannot answer, or to send something the wrong way while he hides.

const _INTERVAL := 0.25
## Seconds a stone has to spare before the blow it is meant to stop.
const _MARGIN := 0.06

@export var naani: Naani

var _tuning: CompanionTuning
var _ready_in := 6.0
var _until_think := 0.0


func _ready() -> void:
	_tuning = naani.tuning
	Events.attack_telegraphed.connect(_on_attack_telegraphed)


func _physics_process(delta: float) -> void:
	_ready_in -= delta
	_until_think -= delta
	if _until_think <= 0.0:
		_until_think = _INTERVAL
		if can_throw():
			_look_for_someone_to_mislead()


func can_throw() -> bool:
	return _ready_in <= 0.0 and naani.has_free_hands()


## Seconds from the decision until a stone would strike something at this distance.
func seconds_to(distance: float) -> float:
	return _tuning.throw_windup + distance / _tuning.stone_speed


## Throws at a creature, to hit it.
func strike(creature: Creature) -> void:
	_ready_in = _tuning.stone_rest
	naani.states.travel(&"Throw", {"creature": creature})


## Throws at a place, to be heard there.
func mislead(where: Vector3) -> void:
	_ready_in = _tuning.stone_rest
	naani.states.travel(&"Throw", {"where": where})


func _on_attack_telegraphed(creature: Node3D, seconds: float) -> void:
	var attacker := creature as Creature
	if attacker == null or not can_throw() or attacker.quarry != naani.him():
		return
	var distance := naani.global_position.distance_to(attacker.global_position)
	if distance < _tuning.stone_range.x or distance > _tuning.stone_range.y:
		return
	if seconds_to(distance) > seconds - _MARGIN or attacker.hurtbox == null:
		return
	if _is_he_in_need(attacker) and naani.can_see(attacker.global_position + Vector3.UP):
		strike(attacker)


## He does not need her for a blow that he sees coming with his strength about him.
func _is_he_in_need(attacker: Creature) -> bool:
	var him := naani.him()
	return (
		him.vigour.ratio() < _tuning.saves_below
		or him.bond.is_busy()
		or him.states.is_in(&"Hurt")
		or not PlayerView.contains(attacker, 50.0)
	)


## Something is searching for him while he keeps down: a stone falls somewhere else.
func _look_for_someone_to_mislead() -> void:
	var him := naani.him()
	if him == null or him.stance != Player.Stance.CROUCH or naani.ears.nearest_hunter() != null:
		return
	for node in get_tree().get_nodes_in_group(Creature.GROUP):
		var creature := node as Creature
		if creature == null or creature.senses.state != Senses.Awareness.SEEKING:
			continue
		if creature is SilentOne or not creature.is_alive():
			continue
		var distance := creature.distance_to(him.global_position)
		if distance > _tuning.distract_within or creature.senses.is_target_visible:
			continue
		mislead(_place_to_mislead(him, creature))
		return


## Past the creature and to one side, away from both of them.
func _place_to_mislead(him: Player, creature: Creature) -> Vector3:
	var beyond := (creature.global_position - him.global_position) * Vector3(1.0, 0.0, 1.0)
	var side := 1.0 if randf() < 0.5 else -1.0
	var way := beyond.normalized().rotated(Vector3.UP, 0.7 * side)
	return him.global_position + way * maxf(beyond.length() + 6.0, _tuning.distract_throw)
