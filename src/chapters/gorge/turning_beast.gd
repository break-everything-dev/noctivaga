class_name TurningBeast
extends Extra
## A Hound that is there before he is. It breathes, and each breath draws it; it lifts its head
## towards him; and then it turns away and goes, for reasons of its own.

const _NEAR := 17.0
const _TOO_NEAR := 6.0
const _BREATHS := 3
const _BETWEEN_BREATHS := 1.9
const _PACE := 2.4
const _FOOTFALL := 0.36

@export var echo: EchoField
## Where it goes, out of hearing.
@export var goes_to: Node3D

var _player: Player
var _is_met := false
var _is_leaving := false
var _until_footfall := 0.0


func _ready() -> void:
	super()
	Events.player_ready.connect(func(who: Node3D) -> void: _player = who as Player)


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	if not _is_met and echo.strength > 0.5 and _distance() < _NEAR:
		_is_met = true
		_be_met()
	if _is_leaving:
		_until_footfall -= delta
		if _until_footfall <= 0.0:
			_until_footfall = _FOOTFALL
			Audio.sfx(&"hound_step", global_position)
			echo.ring(global_position, 2.2, 0.7, 1.2)


func _be_met() -> void:
	for breath in _BREATHS:
		Audio.sfx(&"hound_pant", global_position, -6.0)
		echo.ring(global_position + Vector3.UP * 0.8, 3.6, 0.95, 2.4)
		if breath == 1:
			play_animation(&"sniff")
		if _distance() < _TOO_NEAR:
			break
		await get_tree().create_timer(_BETWEEN_BREATHS, false, true).timeout
	_is_leaving = true
	walk_to(goes_to.global_position, _PACE)
	play_animation(&"trot")
	await (
		get_tree()
		. create_timer(global_position.distance_to(goes_to.global_position) / _PACE)
		. timeout
	)
	queue_free()


func _distance() -> float:
	return global_position.distance_to(_player.global_position)
