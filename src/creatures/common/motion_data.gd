class_name MotionData
extends RefCounted
## What the art pipeline measured about the animations: how fast each gait covers ground and when
## each blow would strike. Play never depends on it; it only keeps feet and blows honest.

const _SPEEDS := "res://data/tuning/anim_speeds.json"
const _STRIKES := "res://data/tuning/strike_windows.json"

static var _speeds: Dictionary = {}
static var _strikes: Dictionary = {}
static var _is_loaded := false


## Metres per second a clip was made for, or [param fallback] if nobody measured it.
static func speed_of(model: StringName, clip: StringName, fallback: float) -> float:
	_load()
	var value: Variant = (_speeds.get(String(model), {}) as Dictionary).get(String(clip))
	return value as float if value is float else fallback


## Seconds into a clip at which the blow begins and ends, or zero if nobody measured it.
static func strike_of(model: StringName, clip: StringName) -> Vector2:
	_load()
	var value: Variant = (_strikes.get(String(model), {}) as Dictionary).get(String(clip))
	if value is Array and (value as Array).size() >= 2:
		return Vector2((value as Array)[0] as float, (value as Array)[1] as float)
	return Vector2.ZERO


static func _load() -> void:
	if _is_loaded:
		return
	_is_loaded = true
	if FileAccess.file_exists(_SPEEDS):
		_speeds = JsonFile.read_dictionary(_SPEEDS)
	if FileAccess.file_exists(_STRIKES):
		_strikes = JsonFile.read_dictionary(_STRIKES)
