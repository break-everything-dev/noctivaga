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

## Warm light of the city on his back, for as long as he is near the Circle.
const _RIM_OUTSIDE := 55.0
## Metres from the Circle to the middle of the Redoubt as this chapter shows it. At its true place
## it is a wall of windows without an outline; from here one sees that it is a pyramid.
const _SEEN_FROM := 13400.0

@export_group("Air")
@export var ambience := &"dunes"
@export var ambience_under_the_ear := &"watcher"

var _rim_energy := 0.0
var _until_tower := _TOWER_REST
var _quiet_for := 0.0

@onready var _road_zone: Marker3D = %RoadMiddle
@onready var _rim: SpotLight3D = %CityLight
@onready var _circle: Node3D = %CircleOfLight
@onready var _vale_zone: Marker3D = %ValeIn


func begin(checkpoint: StringName) -> void:
	super(checkpoint)
	(region.get_node(^"SetPieces/great_redoubt") as Node3D).position.z = _SEEN_FROM
	_rim_energy = _rim.light_energy
	Audio.ambience(ambience)
	play(&"circle")
	player.murmurs.idle_set = &"idle_dunes"
	Events.speech_started.connect(func(_line: Dictionary) -> void: _quiet_for = 0.0)


func _physics_process(delta: float) -> void:
	if player == null:
		return
	_warm_his_back()
	_quiet_for += delta
	_until_tower -= delta
	var z := player.global_position.z
	var is_by_the_road := absf(z - _road_zone.global_position.z) < 34.0
	player.murmurs.idle_set = &"idle_road" if is_by_the_road else &"idle_dunes"
	if _until_tower <= 0.0 and _quiet_for > _TOWER_SILENCE and _is_calm() and not is_by_the_road:
		if z > _vale_zone.global_position.z and Speech.bark(&"watch_from_tower"):
			_until_tower = _TOWER_REST


func _warm_his_back() -> void:
	var at := player.global_position
	_rim.global_position = at + Vector3(2.6, 5.4, 6.4)
	var outside := maxf(_circle.global_position.z - at.z, 0.0)
	_rim.light_energy = _rim_energy * (1.0 - smoothstep(0.0, _RIM_OUTSIDE, outside))
	_rim.visible = _rim.light_energy > 0.01


## Nothing hunts him and nothing needs his attention.
func _is_calm() -> bool:
	return has_told(&"first_fire") and not player.hunters.is_any() and not player.is_locked()
