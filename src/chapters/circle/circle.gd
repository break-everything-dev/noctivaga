class_name CircleChapter
extends StoryChapter
## Chapter 2, the Grey Dunes: over the Circle, past the first of everything that lives in the
## dark, across the Road, and beneath the ear of the Watcher of the North-East.
##
## What happens in one place is in the episodes; this script only holds what runs all the way
## through: the air, his idle thoughts, and the old man at the Glass.

## Seconds between two words from the Tower, and how long it must have been quiet before one.
const _TOWER_REST := 95.0
const _TOWER_SILENCE := 20.0

@export_group("Air")
@export var ambience := &"dunes"
@export var ambience_under_the_ear := &"watcher"

var _until_tower := _TOWER_REST
var _quiet_for := 0.0

@onready var _road_zone: Marker3D = %RoadMiddle
@onready var _vale_zone: Marker3D = %ValeIn


func begin(checkpoint: StringName) -> void:
	super(checkpoint)
	Audio.ambience(ambience)
	Audio.music(&"circle")
	player.murmurs.idle_set = &"idle_dunes"
	Events.speech_started.connect(func(_line: Dictionary) -> void: _quiet_for = 0.0)


func _physics_process(delta: float) -> void:
	if player == null:
		return
	_quiet_for += delta
	_until_tower -= delta
	var z := player.global_position.z
	var is_by_the_road := absf(z - _road_zone.global_position.z) < 34.0
	player.murmurs.idle_set = &"idle_road" if is_by_the_road else &"idle_dunes"
	if _until_tower <= 0.0 and _quiet_for > _TOWER_SILENCE and _is_calm() and not is_by_the_road:
		if z > _vale_zone.global_position.z and Speech.bark(&"watch_from_tower"):
			_until_tower = _TOWER_REST


## Nothing hunts him and nothing needs his attention.
func _is_calm() -> bool:
	return has_told(&"first_fire") and not player.hunters.is_any() and not player.is_locked()
