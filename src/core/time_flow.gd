class_name TimeFlow
extends RefCounted
## The only place that touches [member Engine.time_scale].
##
## Two things want it at once: the autopilot's speed for the whole run and hit-stop for a few
## frames. Keeping them apart here stops one from undoing the other.

const _STOPPED := 0.05

static var _speed := 1.0
static var _stop_count := 0


## Runs the whole game faster or slower, for automated runs.
static func set_speed(speed: float) -> void:
	_speed = speed
	_apply()


## Holds the world for a moment, so that a blow has weight. [param seconds] is real time; keep it
## under a tenth of a second or it reads as a stutter.
static func hit_stop(tree: SceneTree, seconds: float) -> void:
	_stop_count += 1
	_apply()
	await tree.create_timer(seconds / _speed, true, false, true).timeout
	_stop_count -= 1
	_apply()


static func _apply() -> void:
	Engine.time_scale = _speed * (_STOPPED if _stop_count > 0 else 1.0)
