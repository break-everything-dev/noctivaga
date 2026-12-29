class_name Scorch
extends Node3D
## The heat of the Fountain. The rock round it is glazed as far as it reaches, and in there, while
## the flame stands, whoever it can see is burnt. Behind a stone it is only warm.
##
## Nobody loses anything to a rule he has not met: the first blaze of a visit only makes his cloak
## smoke. After that he has [member grace] in every blaze, and time to run between two burns.

## His cloak smokes. It has cost him nothing yet.
signal warned

## Seconds in the first blaze before his cloak smokes, and outside the ring before that is
## forgotten.
const _SMOKES_AFTER := 0.35
const _VISIT_ENDS_AFTER := 12.0
const _CHEST := 1.1

## Metres, flat, within which it burns: the edge of the glaze.
@export var reach := 33.0
@export var harm := 15.0
## Seconds in the blaze before it hurts.
@export var grace := 1.5
@export var between_burns := 2.2
@export var rhythm: FountainRhythm
@export var smoke: GPUParticles3D

var player: Player

var _blazing_for := 0.0
var _until_burn := 0.0
var _away_for := 0.0
var _is_warned := false


func _ready() -> void:
	Events.player_ready.connect(func(who: Node3D) -> void: player = who as Player)


func _physics_process(delta: float) -> void:
	if player == null:
		return
	_until_burn = maxf(_until_burn - delta, 0.0)
	var is_inside := covers(player.global_position)
	_away_for = 0.0 if is_inside else _away_for + delta
	if _away_for > _VISIT_ENDS_AFTER:
		_is_warned = false
	if not is_inside or rhythm.level < 0.5 or not _sees(player.global_position):
		_blazing_for = maxf(_blazing_for - delta * 2.0, 0.0)
		return
	if _blazing_for <= 0.0:
		Audio.sfx(&"scorch", player.global_position)
	_blazing_for += delta
	if not _is_warned:
		if _blazing_for >= _SMOKES_AFTER:
			_is_warned = true
			_blazing_for = delta
			_let_him_smoke()
			warned.emit()
	elif _blazing_for >= grace and _until_burn <= 0.0:
		_until_burn = between_burns
		_let_him_smoke()
		player.vigour.hurtbox.receive(DamageInfo.create(harm, &"generic"))


## Whether a place lies on the glaze.
func covers(point: Vector3) -> bool:
	return ((point - global_position) * Vector3(1.0, 0.0, 1.0)).length() <= reach


func _sees(feet: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		global_position, feet + Vector3.UP * _CHEST, Layers.WORLD
	)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _let_him_smoke() -> void:
	Input.start_joy_vibration(0, 0.2, 0.05, 0.25)
	if smoke != null:
		smoke.global_position = player.global_position + Vector3.UP * _CHEST
		smoke.restart()
