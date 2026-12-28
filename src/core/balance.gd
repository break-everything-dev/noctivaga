class_name Balance
extends RefCounted
## The one place where difficulty and assists turn into numbers.
##
## Everything else asks here at the moment it needs a number and never looks at the difficulty
## itself, so a change in the menu takes effect at once and in every system.

const _TABLE := "res://data/tuning/balance.tres"

static var _tuning: BalanceTuning


## Multiplies damage that reaches the Wanderer.
static func damage_taken() -> float:
	if Settings.get_value(&"game.invulnerable"):
		return 0.0
	return _current().damage_taken


## Multiplies how fast creatures notice things.
static func detection_speed() -> float:
	var forgiveness := Settings.get_value(&"game.stealth_forgiveness") as float
	return _current().detection_speed * lerpf(1.0, _table().most_forgiving_detection, forgiveness)


## Multiplies how long an attack announces itself.
static func tell_time() -> float:
	return _current().tell_time


## How far from the beat, in seconds, a tap of the Word may be.
static func word_window() -> float:
	var forgiveness := Settings.get_value(&"game.rhythm_forgiveness") as float
	return _current().word_window + _table().extra_word_window * forgiveness


## False when one press should send the Word even where the story asks for a rhythm.
static func must_tap_word() -> bool:
	return Settings.get_value(&"game.tap_the_word")


static func _current() -> DifficultyTuning:
	return _table().levels[StringName(Settings.get_value(&"game.difficulty") as String)]


static func _table() -> BalanceTuning:
	if _tuning == null:
		_tuning = load(_TABLE)
	return _tuning
