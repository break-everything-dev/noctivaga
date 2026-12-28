class_name Tension
extends Node
## Feeds the music how much danger he is in. It rises fast and sinks slowly, as a pulse does.

const _HUNTED := 0.65
const _PER_FURTHER_HUNTER := 0.12
const _SOUGHT := 0.35
const _HURT_SHARE := 0.2
const _RISE := 0.9
const _SINK := 0.12
const _REACH := 45.0

## Chapters take over the intensity by turning this off, for example where it follows a story.
var enabled := true
## From 0, calm, to 1.
var level := 0.0

var _seekers: Dictionary[int, bool] = {}

@onready var _player := owner as Player


func _ready() -> void:
	Events.awareness_changed.connect(_on_awareness_changed)


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	var wanted := _danger()
	level = move_toward(level, wanted, (_RISE if wanted > level else _SINK) * delta)
	Audio.intensity(level)


func _danger() -> float:
	var danger := _SOUGHT if not _seekers.is_empty() else 0.0
	var hunters := _player.hunters.near(_player.global_position, _REACH).size()
	if hunters > 0:
		danger = _HUNTED + _PER_FURTHER_HUNTER * (hunters - 1)
		danger += _HURT_SHARE * (1.0 - _player.vigour.ratio())
	return clampf(maxf(danger, _player.pull.dread), 0.0, 1.0)


func _on_awareness_changed(creature: Node3D, state: Senses.Awareness) -> void:
	if state == Senses.Awareness.SEEKING:
		_seekers[creature.get_instance_id()] = true
	else:
		_seekers.erase(creature.get_instance_id())
