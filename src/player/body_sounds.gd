class_name BodySounds
extends Node3D
## Breath and heart: how he is, for those who listen.
##
## Three loops run all the time and only their levels move, so nothing ever starts or stops
## audibly. In the House they are among the last sounds to leave.

const _SILENT_DB := -60.0
const _FOLLOW := 1.6
const _HEART_FROM := 0.45

var _levels: Dictionary[StringName, float] = {
	&"breath_easy": 0.0, &"breath_hard": 0.0, &"heart": 0.0
}
var _players: Dictionary[StringName, AudioStreamPlayer3D] = {}

@onready var _player := owner as Player


func _ready() -> void:
	for id: StringName in _levels:
		var player := Audio.loop(id, self)
		if player != null:
			player.volume_db = _SILENT_DB
			_players[id] = player
	Events.player_hurt.connect(
		func(_amount: float, _source: Node) -> void: Audio.sfx(&"hurt", global_position)
	)


func _process(delta: float) -> void:
	if _players.is_empty():
		return
	var strain := maxf(1.0 - _player.stamina.ratio(), _player.pull.dread * 0.7)
	var weakness := 1.0 - _player.vigour.ratio() / _HEART_FROM
	_follow(&"breath_hard", smoothstep(0.25, 0.8, strain), delta)
	# Quiet breath is only heard when he holds still and listens.
	var stillness := 1.0 if _player.is_listening() else 0.25
	_follow(&"breath_easy", (1.0 - smoothstep(0.1, 0.5, strain)) * stillness, delta)
	_follow(&"heart", clampf(maxf(weakness, _player.pull.dread), 0.0, 1.0), delta)


func _follow(id: StringName, wanted: float, delta: float) -> void:
	if not _players.has(id):
		return
	_levels[id] = move_toward(_levels[id], wanted, _FOLLOW * delta)
	_players[id].volume_db = maxf(linear_to_db(_levels[id]), _SILENT_DB)
