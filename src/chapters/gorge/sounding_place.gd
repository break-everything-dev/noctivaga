class_name SoundingPlace
extends Node3D
## Something in the dark that goes on making a small sound by itself, such as water that falls, and
## is drawn by it. It is there whether anybody throws a stone or not.

@export var sound: StringName = &"drip"
## Seconds from one to the next: the least and the most.
@export var every := Vector2(1.2, 2.0)
@export var gain_db := 0.0
@export_group("Lines")
@export var echo: EchoField
@export var radius := 7.0
@export var loudness := 0.8
@export var linger := 2.4
## Farther from him than this it does nothing.
@export var heard_within := 38.0

var _player: Player
var _until_next := 0.0


func _ready() -> void:
	Events.player_ready.connect(func(who: Node3D) -> void: _player = who as Player)


func _physics_process(delta: float) -> void:
	_until_next -= delta
	if _until_next > 0.0 or _player == null:
		return
	_until_next = randf_range(every.x, every.y)
	if global_position.distance_to(_player.global_position) < heard_within:
		Audio.sfx(sound, global_position, gain_db)
		echo.ring(global_position, radius, loudness, linger)
