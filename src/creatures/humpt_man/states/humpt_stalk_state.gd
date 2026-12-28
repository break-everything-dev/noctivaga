class_name HumptStalkState
extends HumptState
## Closes in when nobody looks. Looked at, he freezes or slips behind the next rock and peeps
## out. He never steps into the light of his own will.

enum Mode { CREEP, HIDE, PEEP, FREEZE }

const _ARRIVED := 0.7
## Seconds between two searches for cover.
const _SEARCH_EVERY := 1.1
## Seconds after the last look at him before he moves again.
const _TRUST := 0.45
const _FEEL_AHEAD := 1.4

var _mode := Mode.CREEP
var _mode_time := 0.0
var _until_search := 0.0
var _cover := Vector3.INF
var _peep_to := Vector3.ZERO
var _until_peep := 0.0
var _unwatched_for := 0.0
var _is_light_ahead := false
var _is_in_light := false


func enter(_message: Dictionary = {}) -> void:
	man.animator.stop_action()
	_cover = Vector3.INF
	_unwatched_for = 0.0
	_until_search = 0.0
	_begin(Mode.CREEP)


func exit() -> void:
	man.animator.look_at(null)
	man.animator.stop_action()


func think(passed: float) -> void:
	if man.senses.state != Senses.Awareness.HUNTING:
		go_by_awareness()
		return
	if shrink_from_light() or man.band == null or not is_instance_valid(man.band.prey):
		return
	man.animator.look_at(man.band.prey)
	_until_search -= passed
	_until_peep -= passed
	var is_watched := man.is_watched()
	_unwatched_for = 0.0 if is_watched else _unwatched_for + passed
	_is_light_ahead = _is_light_at(_FEEL_AHEAD)
	_is_in_light = _is_light_at(0.0)
	match _mode:
		Mode.CREEP:
			if is_watched:
				_take_cover()
		Mode.FREEZE:
			if _unwatched_for > _TRUST:
				_begin(Mode.CREEP)
			elif _until_search <= 0.0:
				_take_cover()
		Mode.HIDE:
			if _unwatched_for > tuning.peep_every.y:
				_begin(Mode.CREEP)
			elif _until_peep <= 0.0 and man.distance_to(_cover) < _ARRIVED:
				_lean_out()
		Mode.PEEP:
			if _mode_time > tuning.peep_time:
				_begin(Mode.HIDE)


func physics_tick(delta: float) -> void:
	_mode_time += delta
	var band := man.band
	if band == null or not is_instance_valid(band.prey):
		man.mover.travel_to(man.senses.last_known, tuning.creep_speed, delta)
		return
	var to_prey := man.offset_to(band.prey_at())
	if _is_in_light and _mode != Mode.HIDE:
		# Backing off, never turning his back.
		man.mover.sidle(-to_prey.normalized() * tuning.walk_speed, to_prey, delta)
		return
	match _mode:
		Mode.CREEP:
			_creep(to_prey, delta)
		Mode.FREEZE:
			man.mover.stand(delta, to_prey)
		Mode.HIDE:
			if man.distance_to(_cover) > _ARRIVED:
				man.mover.travel_to(_cover, tuning.walk_speed * 1.5, delta)
			else:
				man.mover.stand(delta, to_prey)
		Mode.PEEP:
			man.mover.sidle(
				man.offset_to(_peep_to).limit_length(1.0) * tuning.walk_speed, to_prey, delta
			)


func _creep(to_prey: Vector3, delta: float) -> void:
	var distance := to_prey.length()
	if distance <= tuning.closest_creep or _is_light_ahead:
		man.mover.stand(delta, to_prey)
		return
	var goal := man.band.prey_at() + man.band.side_of(man) * tuning.closest_creep * 0.9
	var is_far := distance > tuning.watched_range * 0.8
	man.mover.travel_to(goal, tuning.walk_speed if is_far else tuning.creep_speed, delta)


func _take_cover() -> void:
	if _until_search > 0.0:
		return
	_until_search = _SEARCH_EVERY
	var camera := man.get_viewport().get_camera_3d()
	var spot := HidingPlace.near(man, camera.global_position)
	if spot.is_finite():
		_cover = spot
		_begin(Mode.HIDE)
	elif _mode != Mode.FREEZE:
		_begin(Mode.FREEZE)


## One step out from behind the rock, on the side where he can see.
func _lean_out() -> void:
	var to_prey := man.offset_to(man.band.prey_at()).normalized()
	var side := to_prey.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	_peep_to = _cover + side * tuning.peep_step
	man.voice(&"humpt_breath")
	_begin(Mode.PEEP)


## Whether there is light he does not like some steps nearer to the prey.
func _is_light_at(metres: float) -> bool:
	var step := man.offset_to(man.band.prey_at()).normalized() * metres
	var ahead := man.global_position + step + Vector3.UP * 1.1
	return LightField.exposure_at(ahead) > tuning.shuns_light


func _begin(mode: Mode) -> void:
	_mode = mode
	_mode_time = 0.0
	if mode == Mode.HIDE:
		_until_peep = randf_range(tuning.peep_every.x, tuning.peep_every.y)
	if mode == Mode.HIDE or mode == Mode.FREEZE:
		man.animator.play(&"crouch_hide", 0.0, 0.25)
	else:
		man.animator.stop_action()
