class_name NaaniThrowState
extends NaaniState
## One of her stones, thrown hard at something or softly at a place.

const _LOB_SPEED := 11.0

var _creature: Creature
var _where := Vector3.ZERO
var _has_thrown := false
var _time := 0.0


func enter(message: Dictionary = {}) -> void:
	_creature = message.get("creature") as Creature
	_where = message.get("where", Vector3.ZERO)
	_has_thrown = false
	_time = 0.0
	naani.animator.play(&"throw", tuning.throw_time)
	Audio.sfx(&"naani_throw", naani)


func exit() -> void:
	naani.animator.stop_action()


func physics_tick(delta: float) -> void:
	_time += delta
	if is_instance_valid(_creature):
		_where = _creature.global_position + Vector3.UP * 1.1
	naani.locomotion.drive(Vector3.ZERO, gait.walk_speed, delta)
	naani.locomotion.face(naani.flat_to(_where), delta)
	naani.animator.move(naani.locomotion.flat_velocity, &"stand")
	if not _has_thrown and _time >= tuning.throw_windup:
		_throw()
	elif _time >= tuning.throw_time:
		var him := naani.him()
		var is_held := him != null and him.bond.companion == naani
		go(&"Hand" if is_held else &"Follow")


func _throw() -> void:
	_has_thrown = true
	var hand := naani.global_transform * Vector3(0.3, 1.5, -0.35)
	var is_blow := is_instance_valid(_creature)
	var speed := tuning.stone_speed if is_blow else _LOB_SPEED
	var seconds := maxf(hand.distance_to(_where) / speed, 0.05)
	var goal := _where
	if is_blow:
		goal += _creature.velocity * seconds
	var blow := DamageInfo.create(
		tuning.stone_damage if is_blow else 0.0, &"stone", naani, tuning.stone_stagger
	)
	var stone := HurledStone.hurl(hand, goal, seconds, blow)
	stone.clatter = 0.0 if is_blow else tuning.stone_clatter
	if is_blow:
		Speech.bark(&"naani_fights", naani)
