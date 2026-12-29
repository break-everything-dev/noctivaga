class_name Ears
extends Node
## Naani hears farther than he does. She names what is out there before he can see it, says where,
## points, and goes down when it is near.
##
## A pack or a band counts as one thing: she warns of it once, tells him when it is gone, and
## does not repeat herself.

## She has heard something new and is about to say so.
signal warned(creature: Creature)
signal all_clear

const _INTERVAL := 0.2
## Seconds before the same thing is worth another word.
const _REPEAT_AFTER := 50.0
const _GONE_FACTOR := 1.35
## Seconds of quiet before she says that it is over, and between two such remarks.
const _QUIET_FOR := 4.0
const _RELIEF_REST := 60.0
## Seconds after which a warning is no longer worth saying.
const _WORDS_KEEP := 4.0
## Closer than this and lit, he can see it for himself.
const _PLAIN_SIGHT := 16.0

@export var naani: Naani
@export var warnings: Array[CompanionWarning] = []

## What she listens to at the moment: the nearest thing she has warned of. Null in peace.
var worry: Creature

var _until_think := 0.0
var _clock := 0.0
var _warned_at: Dictionary[int, float] = {}
var _hunters: Array[Creature] = []
var _quiet_for := 0.0
var _relieved_at := -INF
## What she has said in this chapter, and the kinds she has named.
var _said: Dictionary[StringName, bool] = {}
var _named: Dictionary[CompanionWarning, bool] = {}
var _unsaid: Creature
var _unsaid_for := 0.0
var _was_worried := false


func _physics_process(delta: float) -> void:
	_clock += delta
	_until_think -= delta
	if _until_think <= 0.0 and naani.is_herself():
		_until_think = _INTERVAL
		_listen()


## The hunter nearest to him that is after either of them, or null.
func nearest_hunter() -> Creature:
	return _hunters[0] if not _hunters.is_empty() and is_instance_valid(_hunters[0]) else null


func hunters() -> Array[Creature]:
	return _hunters


func warning_for(creature: Creature) -> CompanionWarning:
	for warning in warnings:
		if warning.kind == creature.kind:
			return warning
	return null


func _listen() -> void:
	var player := naani.him()
	if player == null:
		return
	_hunters.clear()
	var nearest: Creature = null
	var nearest_distance := INF
	for node in get_tree().get_nodes_in_group(Creature.GROUP):
		var creature := node as Creature
		if creature == null or not creature.is_alive() or creature.is_dormant():
			continue
		var distance := naani.global_position.distance_to(creature.global_position)
		if creature.is_hunting() and distance < 30.0:
			_hunters.append(creature)
		var warning := warning_for(creature)
		if warning == null:
			continue
		var reach := warning.hears_within * (_GONE_FACTOR if creature == worry else 1.0)
		if distance < reach and distance < nearest_distance:
			nearest = creature
			nearest_distance = distance
	_hunters.sort_custom(
		func(a: Creature, b: Creature) -> bool:
			return a.distance_to(player.global_position) < b.distance_to(player.global_position)
	)
	worry = nearest
	if worry != null:
		_quiet_for = 0.0
		_was_worried = _was_worried or _warned_at.has(_company_of(worry))
		_maybe_warn(player)
	else:
		_breathe_out()
	if _unsaid != null:
		_speak_up(player)


func _maybe_warn(player: Player) -> void:
	var company := _company_of(worry)
	var is_news := _clock - (_warned_at.get(company, -INF) as float) > _REPEAT_AFTER
	if not is_news or player.is_locked():
		return
	if not _hunters.is_empty() or _is_plain(player, worry):
		# No use telling him what he is fighting.
		_warned_at[company] = _clock
		return
	_warned_at[company] = _clock
	_was_worried = true
	# Her hand is quicker than her tongue: words wait for a gap, the warning does not.
	_unsaid = worry
	_unsaid_for = 0.0
	warned.emit(worry)


## Says what it is and where, as one sentence, unless the moment has passed.
func _speak_up(player: Player) -> void:
	_unsaid_for += _INTERVAL
	if not is_instance_valid(_unsaid) or _unsaid_for > _WORDS_KEEP or not _hunters.is_empty():
		_unsaid = null
		return
	if Speech.is_speaking():
		return
	var warning := warning_for(_unsaid)
	var is_many := _count(_company_of(_unsaid)) >= warning.many and not warning.several.is_empty()
	var line := _something_new(warning, is_many)
	if line != &"":
		Speech.say(line, naani)
	Speech.bark_next(StringName("naani_%s" % _side_of(player, _unsaid)), naani)
	_unsaid = null


## Nothing is said twice in one chapter; said the second time it would be a machine that speaks.
## When she has no new word for it, she only says where it is.
func _something_new(warning: CompanionWarning, is_many: bool) -> StringName:
	var is_known := _named.has(warning)
	_named[warning] = true
	var first := warning.several if is_many else warning.one
	for lines: Array[StringName] in [warning.again, first] if is_known else [first]:
		var fresh := lines.filter(func(line: StringName) -> bool: return not _said.has(line))
		if not fresh.is_empty():
			var line := fresh.pick_random() as StringName
			_said[line] = true
			return line
	return &""


func _breathe_out() -> void:
	_quiet_for += _INTERVAL
	if not _was_worried or _quiet_for < _QUIET_FOR:
		return
	_was_worried = false
	all_clear.emit()
	if _clock - _relieved_at > _RELIEF_REST and Speech.bark(&"naani_all_clear", naani):
		_relieved_at = _clock


## What belongs together is one thing: a pack, a band, or the creature by itself.
func _company_of(creature: Creature) -> int:
	if creature is NightHound and (creature as NightHound).pack != null:
		return (creature as NightHound).pack.get_instance_id()
	if creature is HumptMan and (creature as HumptMan).band != null:
		return (creature as HumptMan).band.get_instance_id()
	return creature.get_instance_id()


func _count(company: int) -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group(Creature.GROUP):
		var creature := node as Creature
		if creature != null and creature.is_alive() and _company_of(creature) == company:
			count += 1
	return count


func _is_plain(player: Player, creature: Creature) -> bool:
	var chest := creature.global_position + Vector3.UP * 1.2
	return (
		creature.distance_to(player.global_position) < _PLAIN_SIGHT
		and PlayerView.sees(creature, 34.0)
		and LightField.exposure_at(chest) > 0.12
	)


## As he sees it: left, right, ahead or behind.
func _side_of(player: Player, creature: Creature) -> StringName:
	var offset := (creature.global_position - player.global_position) * Vector3(1.0, 0.0, 1.0)
	var angle := rad_to_deg(player.camera.forward().signed_angle_to(offset, Vector3.UP))
	if absf(angle) < 40.0:
		return &"ahead"
	if absf(angle) > 135.0:
		return &"behind"
	return &"left" if angle > 0.0 else &"right"
