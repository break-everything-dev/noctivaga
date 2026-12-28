class_name HousePull
extends Node3D
## What draws the Wanderer to the House of Silence. Place it in the open door.
##
## It grows with nearness, and with looking: the longer he keeps his eyes on the lit windows, the
## surer it has him. Turning away loosens the hold, the light of the Diskos weakens the pull, and
## the true Word breaks it.

## It has him: he has looked too long.
signal took_hold
signal let_go

const _INTERVAL := 0.1

@export var tuning: HouseTuning
@export var is_awake := true:
	set(value):
		is_awake = value
		if not value and is_node_ready():
			_release_player()

## From 0 (free) to 1 (it has him).
var hold := 0.0
## The pull at this moment, for effects and for sound.
var strength := 0.0

var _until_think := 0.0
var _rests_for := 0.0
var _has_him := false


func _ready() -> void:
	if tuning == null:
		tuning = load("res://data/tuning/creatures/house.tres")
	Events.word_sent.connect(_on_word_sent)


func _exit_tree() -> void:
	Unease.lift(self)


func _physics_process(delta: float) -> void:
	_rests_for = maxf(_rests_for - delta, 0.0)
	_until_think -= delta
	if _until_think > 0.0 or not is_awake:
		return
	_until_think = _INTERVAL
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if player != null:
		_draw(player)


## How near he is to it, from 0 (out of reach) to 1 (at the door).
func nearness_of(point: Vector3) -> float:
	var distance := global_position.distance_to(point)
	return smoothstep(tuning.felt_from, tuning.strongest_at, distance)


func _draw(player: Player) -> void:
	var nearness := nearness_of(player.global_position)
	if nearness <= 0.0:
		if strength > 0.0:
			_release_player()
		return
	_update_hold(player, nearness)
	var grip := lerpf(tuning.pull_without_hold, 1.0, hold)
	strength = tuning.strongest_pull * nearness * grip if _rests_for <= 0.0 else 0.0
	player.set_pull(global_position - player.global_position, strength)
	var dread := nearness * lerpf(0.55, 1.0, hold) * tuning.most_dread
	Unease.report(self, 0.0, dread)


func _update_hold(player: Player, nearness: float) -> void:
	var gaze := player.camera.forward()
	var to_house := (global_position - player.global_position) * Vector3(1.0, 0.0, 1.0)
	var is_looking := rad_to_deg(gaze.angle_to(to_house)) < tuning.gaze_angle
	if is_looking and _rests_for <= 0.0:
		hold = minf(hold + nearness * _INTERVAL / tuning.hold_time, 1.0)
	else:
		hold = maxf(hold - _INTERVAL / tuning.release_time, 0.0)
	if hold >= 1.0 and not _has_him:
		_has_him = true
		took_hold.emit()
	elif hold <= 0.0 and _has_him:
		_has_him = false
		let_go.emit()


func _release_player() -> void:
	strength = 0.0
	hold = 0.0
	Unease.lift(self)
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if player != null:
		player.set_pull(Vector3.ZERO, 0.0)


func _on_word_sent(_at: Vector3, true_word: bool, source: Node) -> void:
	if true_word and source is Player and is_awake:
		_rests_for = tuning.word_rest
		hold = 0.0
