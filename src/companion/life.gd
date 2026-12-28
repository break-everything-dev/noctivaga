class_name Life
extends Node
## What she does when nothing has to be done: looks at him, at the lights, back the way they came;
## hums the half of a tune she knows; says a kind word now and then.

enum Pastime { HIM, LIGHT, BACK, LISTEN }

const _LOOK_FOR := Vector2(1.6, 3.6)

@export var naani: Naani

var _still_for := 0.0
var _until_pastime := 3.0
var _look_left := 0.0
var _until_hum := 20.0
var _until_kindness := 60.0
var _spot := Marker3D.new()


func _ready() -> void:
	_spot.top_level = true
	add_child(_spot)
	_until_kindness = randf_range(naani.tuning.encourage_every.x, naani.tuning.encourage_every.y)


func _physics_process(delta: float) -> void:
	if not naani.is_at_peace():
		_still_for = 0.0
		_look_left = 0.0
		return
	_still_for = _still_for + delta if naani.locomotion.speed() < 0.3 else 0.0
	_until_hum -= delta
	_until_kindness -= delta
	if _look_left > 0.0:
		_look_left -= delta
		if _look_left <= 0.0:
			naani.look_at_something(null)
	elif _still_for > 0.5 or naani.states.is_in(&"Hand"):
		_until_pastime -= delta
		if _until_pastime <= 0.0:
			_begin(_choose())
	_make_small_sounds()


func _choose() -> Pastime:
	if naani.states.is_in(&"Hand"):
		return Pastime.HIM
	var chances: Array[Pastime] = [
		Pastime.HIM, Pastime.HIM, Pastime.LIGHT, Pastime.BACK, Pastime.LISTEN
	]
	return chances.pick_random()


func _begin(pastime: Pastime) -> void:
	_until_pastime = randf_range(naani.tuning.idle_after.x, naani.tuning.idle_after.y)
	_look_left = randf_range(_LOOK_FOR.x, _LOOK_FOR.y)
	match pastime:
		Pastime.HIM:
			naani.look_at_something(naani.him())
		Pastime.LIGHT:
			var light := LightField.brightest_at(naani.global_position + Vector3.UP)
			_glance_at(
				light.global_position if light != null else naani.global_position + Vector3.UP * 9.0
			)
		Pastime.BACK:
			var way := naani.wayfinder.trail.behind(12.0)
			if way.is_finite():
				_glance_at(way + Vector3.UP * 1.4)
		Pastime.LISTEN:
			if _still_for > 1.5 and not naani.states.is_in(&"Rest"):
				naani.animator.play(&"listen", _look_left)


func _glance_at(where: Vector3) -> void:
	_spot.global_position = where
	naani.look_at_something(_spot)


func _make_small_sounds() -> void:
	if Speech.is_speaking():
		return
	if _until_hum <= 0.0:
		_until_hum = randf_range(naani.tuning.hum_every.x, naani.tuning.hum_every.y)
		Audio.sfx(&"naani_hum", naani)
	elif _until_kindness <= 0.0 and not naani.states.is_in(&"Rest"):
		_until_kindness = randf_range(
			naani.tuning.encourage_every.x, naani.tuning.encourage_every.y
		)
		Speech.bark(&"naani_encourages", naani)
