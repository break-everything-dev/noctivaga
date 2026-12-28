class_name Rumble
extends Node
## What the hands feel on a gamepad: blows, the Roar, and the beats of the Word, which can be
## learned by touch alone.

@onready var _player := owner as Player


func _ready() -> void:
	Events.player_hurt.connect(func(_a: float, _s: Node) -> void: _shake(0.6, 0.9, 0.22))
	Events.aether_beat.connect(_on_aether_beat)
	await _player.ready
	_player.diskos.struck.connect(func(_t: Hurtbox, _i: DamageInfo) -> void: _shake(0.5, 0.3, 0.09))
	_player.diskos.roared.connect(func() -> void: _shake(0.8, 1.0, 0.45))
	_player.diskos.ran_dry.connect(func() -> void: _shake(0.3, 0.0, 0.15))


func _shake(weak: float, strong: float, seconds: float) -> void:
	var strength := Settings.get_value(&"controls.vibration") as float
	if not _player.input.is_pad or strength <= 0.0:
		return
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, weak * strength, strong * strength, seconds)


## Heavy beats are felt in the big motor, light ones in the small.
func _on_aether_beat(_at: Vector3, weight: float, source: Node) -> void:
	if source == _player or _player.is_listening():
		_shake(0.45, 0.7 * weight if weight > 0.7 else 0.0, 0.12 if weight > 0.7 else 0.06)
