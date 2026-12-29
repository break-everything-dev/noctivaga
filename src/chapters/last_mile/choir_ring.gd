class_name ChoirRing
extends Node3D
## The Word of ten million people, drawn on the ground around him: a ring of light that nothing
## evil can cross.
##
## It goes home along a path, and it goes in time: a step on every beat, and rest while the Word
## rests. Whoever stays inside is walking in its rhythm without having been told to. It never
## leaves him: it waits when he falls behind and hurries when he runs ahead.

## A beat falls. The windows of the Pyramid answer it.
signal beaten(weight: float)
## He stepped out of the light, or came back into it.
signal left
signal entered

## The Word in one bar of the music.
const _BAR := 3.6
const _STEP_TIME := 0.62
const _PULL := 0.25
const _MOST_PULL := 0.10
## Between two Words the light draws in to this share of its reach.
const _DRAWN_IN := 0.66
const _LETS_GO := 0.42
## Metres per second at which it hurries after somebody who outwalks it, and how far beside the
## way it will go.
const _HURRIES := 2.7
const _BESIDE := 3.0
const _GROUND_GLOW := 0.75
const _LAMP := 1.25
## Bodies are drawn on a layer of their own, so that the light on the ground is not painted on them.
const _BODIES := 2

## The way home. Its curve may run either way; [member goes_back] says which.
@export var line: Path3D
@export var goes_back := true
@export var word: WordRhythm
@export var mark: Decal
@export var curtain: MeshInstance3D
@export var lamp: OmniLight3D
@export var source: LightSource3D
@export_group("Going")
## Metres on a heavy beat; a light one is worth half.
@export var stride := 1.95
## It is never farther ahead of him than this.
@export var leads := 2.6

## Metres across the middle, grows with the number of voices.
var radius := 3.0
## 0 silent and gone, 1 all of them.
var power := 0.0
var player: Player
## How bright the last beat still is, 1 to 0.
var flash := 0.0
var is_going := false
var follows_music := false

var _at := 0.0
var _clock := 0.0
var _step_left := 0.0
var _is_inside := true
var _breath := 1.0


func _ready() -> void:
	(curtain.material_override as ShaderMaterial).set_shader_parameter(&"power", 0.0)
	_show()


## Appears where he stands.
func gather(around: Player) -> void:
	player = around
	_at = _his_place()
	_place()
	reset_physics_interpolation()
	is_going = true
	_clock = 0.0


## Takes somebody out of the painted light. He is still lit by the lamp.
static func keep_clear(who: Node3D) -> void:
	for mesh in who.find_children("*", "VisualInstance3D", true, false):
		if mesh is GeometryInstance3D:
			(mesh as GeometryInstance3D).layers = _BODIES


## The voices stop, all at once.
func fall_silent(seconds: float) -> void:
	is_going = false
	create_tween().tween_property(self, "power", 0.0, seconds)


func grow(to_power: float, to_radius: float, seconds: float) -> void:
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "power", to_power, seconds)
	tween.tween_property(self, "radius", to_radius, seconds)


func holds(point: Vector3) -> bool:
	var offset := (point - global_position) * Vector3(1.0, 0.0, 1.0)
	return power > 0.05 and offset.length() < edge()


## Where the light ends at this moment. It breathes with the beats.
func edge() -> float:
	return radius * lerpf(_DRAWN_IN, 1.0, _breath)


func _physics_process(delta: float) -> void:
	flash = move_toward(flash, 0.0, delta * 1.9)
	var wanted := maxf(flash, 0.0)
	_breath = lerpf(_breath, 1.0, 1.0 - exp(-14.0 * delta)) if wanted > 0.6 else _breath
	_breath = move_toward(_breath, 0.0, delta * _LETS_GO)
	if is_going:
		_keep_time(delta)
		_walk(delta)
		_place()
		_watch_him()
	_show()


func _keep_time(delta: float) -> void:
	var pace := 1.0
	if follows_music:
		var lag := wrapf(fposmod(Audio.music_time(), _BAR) - _clock, -_BAR * 0.5, _BAR * 0.5)
		pace += clampf(lag * _PULL, -_MOST_PULL, _MOST_PULL)
	var before := _clock
	_clock += delta * pace
	for index in word.beats.size():
		if word.beats[index] >= before and word.beats[index] < _clock:
			_beat(word.weights[index])
	_clock = fposmod(_clock, _BAR)


func _beat(weight: float) -> void:
	flash = maxf(flash, weight)
	_step_left += stride * (1.0 if weight > 0.7 else 0.5)
	Events.aether_beat.emit(global_position, weight, self)
	beaten.emit(weight)


## Takes the step of the last beat, but never leaves him.
func _walk(delta: float) -> void:
	var step := minf(_step_left, stride / _STEP_TIME * delta)
	_step_left -= step
	var his := _his_place()
	_at = minf(_at + step, his + leads)
	var behind := his - radius * 0.45
	if _at < behind:
		_at = move_toward(_at, behind, _HURRIES * delta)


## Metres that he has come along the way home.
func _his_place() -> float:
	var curve := line.curve
	var offset := curve.get_closest_offset(line.to_local(player.global_position))
	return curve.get_baked_length() - offset if goes_back else offset


func _place() -> void:
	var curve := line.curve
	var offset := curve.get_baked_length() - _at if goes_back else _at
	var middle := line.to_global(curve.sample_baked(offset, true))
	# He may leave the path; the ring comes with him, unwillingly and not far.
	var beside := (player.global_position - middle) * Vector3(1.0, 0.0, 1.0)
	global_position = middle + (beside * 0.7).limit_length(_BESIDE)


func _watch_him() -> void:
	var inside := holds(player.global_position)
	if inside != _is_inside:
		_is_inside = inside
		if inside:
			entered.emit()
		else:
			left.emit()


func _show() -> void:
	var bright := power * (0.55 + 0.75 * flash)
	visible = power > 0.01
	var reach := edge()
	mark.size = Vector3(reach * 2.0, 14.0, reach * 2.0)
	mark.emission_energy = _GROUND_GLOW * bright
	curtain.scale = Vector3(reach, 1.0, reach)
	(curtain.material_override as ShaderMaterial).set_shader_parameter(&"power", bright)
	lamp.light_energy = _LAMP * bright
	lamp.omni_range = radius * 2.4
	source.radius = reach * 1.15
	source.strength = clampf(power * 1.2, 0.0, 1.2)
