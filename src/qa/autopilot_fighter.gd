class_name AutopilotFighter
extends Node
## Fights the way a decent player does: rolls away on the tell, strikes in the gaps, spins the
## Diskos against those who hate light, and roars when surrounded.
##
## It knows creatures only by what players can perceive: that they hunt, that they announce an
## attack, and (by the group [code]fears_light[/code]) how they take to light.

const FEARS_LIGHT := &"fears_light"
const _ENGAGE := 7.0
const _LIGHT_RANGE := 12.0
## How far a player who looks for trouble looks.
const _SIGHT := 30.0
const _ARM := 2.4
const _BETWEEN_TAPS := 0.24
## Seconds before an announced blow lands at which it rolls. Within the safe time of the roll.
const _ROLL_BEFORE := 0.14
const _CROWD := 3
## Seconds a player who looks for trouble runs after somebody who only walks away.
const _CHASE := 12.0

var _hands: AutopilotHands
var _legs: AutopilotLegs
var _manner: AutopilotManner
var _hunters := Hunters.new()
var _roll_in := -1.0
var _roll_from: Node3D
var _until_tap := 0.0
var _chased: Node3D
var _chased_for := 0.0
var _let_go: Array[int] = []


func setup(hands: AutopilotHands, legs: AutopilotLegs, manner := AutopilotManner.new(&"")) -> void:
	_hands = hands
	_legs = legs
	_manner = manner


func _ready() -> void:
	add_child(_hunters)
	Events.attack_telegraphed.connect(_on_attack_telegraphed)
	Events.chapter_started.connect(_on_chapter_started)


## Fights if there is a fight. Returns false if the way is free.
func act(player: Player, delta: float) -> bool:
	if _manner.fights == AutopilotManner.Fights.NEVER:
		return false
	if _roll_in >= 0.0:
		_roll_in -= delta
		if _roll_in < 0.0:
			_roll(player)
	var foes := _foes_near(player, _LIGHT_RANGE)
	_mind_the_light(player, foes)
	if _manner.fights == AutopilotManner.Fights.ALWAYS:
		foes = _everyone_near(player)
		_weary_of(foes, delta)
	else:
		foes = foes.filter(func(foe: Node3D) -> bool: return _distance(player, foe) < _ENGAGE)
	if foes.is_empty():
		return false
	var foe: Node3D = foes[0]
	if foes.size() >= _CROWD and player.diskos.charge > 60.0 and _distance(player, foe) < 5.0:
		_hands.hold(&"strike")
		return true
	_hands.release(&"strike")
	_legs.go(player, foe.global_position, 1.0 if _distance(player, foe) > _ARM else 0.2, delta)
	_until_tap -= delta
	if _distance(player, foe) < _ARM and _until_tap <= 0.0 and _roll_in < 0.0:
		_until_tap = _BETWEEN_TAPS
		_hands.tap(&"strike")
	return true


## The nearest hunters that can be fought at all, nearest first.
func _foes_near(player: Player, reach: float) -> Array[Node3D]:
	return _hunters.near(player.global_position, reach).filter(_is_alive)


## Whatever lives in sight, whether it has noticed him or not. What a scene still keeps asleep is
## not there for a player.
func _everyone_near(player: Player) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(Creature.GROUP):
		var creature := node as Node3D
		if creature == null or not creature.is_visible_in_tree():
			continue
		if creature.get_instance_id() in _let_go and _distance(player, creature) > _ENGAGE:
			continue
		if _distance(player, creature) < _SIGHT and _is_alive(creature):
			found.append(creature)
	found.sort_custom(
		func(a: Node3D, b: Node3D) -> bool: return _distance(player, a) < _distance(player, b)
	)
	return found


func _weary_of(foes: Array[Node3D], delta: float) -> void:
	var nearest: Node3D = foes[0] if not foes.is_empty() else null
	_chased_for = _chased_for + delta if nearest != null and nearest == _chased else 0.0
	_chased = nearest
	if _chased_for > _CHASE:
		_let_go.append(nearest.get_instance_id())
		foes.erase(nearest)


func _mind_the_light(player: Player, foes: Array[Node3D]) -> void:
	var is_wanted := foes.any(func(foe: Node3D) -> bool: return foe.is_in_group(FEARS_LIGHT))
	if is_wanted and not player.diskos.spinning and player.diskos.charge > 25.0:
		_hands.tap(&"spin")


func _roll(player: Player) -> void:
	if not is_instance_valid(_roll_from) or _distance(player, _roll_from) > _ENGAGE:
		return
	var away := (player.global_position - _roll_from.global_position) * Vector3(1.0, 0.0, 1.0)
	_legs.steer(player, away.normalized().rotated(Vector3.UP, 1.3))
	_hands.release(&"strike")
	_hands.tap(&"dodge")


## Creatures without a hurtbox cannot be fought, only avoided.
func _is_alive(creature: Node3D) -> bool:
	for node in creature.find_children("*", "Health", true, false):
		return not (node as Health).is_depleted()
	return false


func _distance(player: Player, other: Node3D) -> float:
	return player.global_position.distance_to(other.global_position)


func _on_attack_telegraphed(creature: Node3D, seconds: float) -> void:
	_roll_from = creature
	_roll_in = maxf(seconds - _ROLL_BEFORE, 0.0)


func _on_chapter_started(_id: StringName) -> void:
	_roll_in = -1.0
