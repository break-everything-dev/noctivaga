class_name Siege
extends Node3D
## Those who go round the ring of the Word and cannot come in.
##
## They walk along its very edge, lit by it, and every beat drives them back a step. They are no
## hunters with a mind of their own: the edge is all there is to know about them. Whoever puts a
## foot outside is struck at once, by the nearest.

const _COMES_FROM := 46.0
const _RUN := 7.5
const _BACK := 1.1
## Seconds between his step outside and the first blow, and between two blows.
const _AT_ONCE := 0.3
const _AGAIN := 1.25
const _LEAP := 0.36
const _HOUND_HARM := 15.0
const _MAN_HARM := 19.0

@export var ring: ChoirRing
@export var region: Region
@export_range(1, 16) var hounds := 6
@export_range(0, 12) var men := 4
## Seconds until the last of them has come.
@export var gathering := 16.0

var player: Player

var _walkers: Array[Extra] = []
var _angles := PackedFloat32Array()
var _speeds := PackedFloat32Array()
var _reach := PackedFloat32Array()
var _far := PackedFloat32Array()
var _is_hound: Array[bool] = []
var _doing: Array[StringName] = []
var _time := 0.0
var _until_blow := _AT_ONCE
var _leaping := -1
var _is_over := false


func _ready() -> void:
	set_physics_process(false)


## They come, one after another.
func gather() -> void:
	if not _walkers.is_empty():
		return
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for index in hounds + men:
		var is_hound := index % 5 < 3 if men > 0 else true
		var who := Extra.new()
		who.model_name = &"night_hound" if is_hound else &"humpt_man"
		who.height = 1.1 if is_hound else 2.0
		who.visible = false
		add_child(who)
		ChoirRing.keep_clear(who)
		_walkers.append(who)
		_is_hound.append(is_hound)
		_doing.append(&"")
		_angles.append(TAU * (index + random.randf() * 0.7) / (hounds + men))
		_speeds.append((1.0 if index % 2 == 0 else -1.0) * random.randf_range(0.7, 1.35))
		_reach.append(random.randf_range(0.15, 1.5))
		_far.append(_COMES_FROM + gathering * _RUN * index / (hounds + men))
	ring.beaten.connect(_shrink_back)
	ring.left.connect(func() -> void: _until_blow = _AT_ONCE)
	set_physics_process(true)


## The light goes, and they go with it, faster than they came.
func scatter() -> void:
	_is_over = true


func _physics_process(delta: float) -> void:
	_time += delta
	for index in _walkers.size():
		if index != _leaping:
			_go_round(index, delta)
	if not _is_over and _leaping < 0 and not ring.holds(player.global_position):
		_until_blow -= delta
		if _until_blow <= 0.0:
			_until_blow = _AGAIN
			_strike(_nearest())


func _go_round(index: int, delta: float) -> void:
	var who := _walkers[index]
	var edge := ring.edge() + _reach[index]
	if _is_over:
		_far[index] += _RUN * 1.3 * delta
		if _far[index] > _COMES_FROM * 1.6:
			who.visible = false
	else:
		_far[index] = move_toward(_far[index], 0.0, _RUN * delta)
	var distance := edge + _far[index]
	var is_near := _far[index] < 0.3
	_angles[index] += _speeds[index] / maxf(distance, 2.0) * delta
	var middle := ring.global_position
	var out := Vector3(cos(_angles[index]), 0.0, sin(_angles[index]))
	var spot := middle + out * distance
	spot.y = region.height_at(spot)
	# The way he goes, the others come from: nobody stands in the picture between him and home.
	who.visible = distance < _COMES_FROM * 1.5
	who.global_position = (
		who.global_position.lerp(spot, 1.0 - exp(-7.0 * delta)) if is_near else spot
	)
	var facing := middle - who.global_position if not _is_over else who.global_position - middle
	who.rotation.y = lerp_angle(
		who.rotation.y, atan2(-facing.x, -facing.z), 1.0 - exp(-8.0 * delta)
	)
	_do(index, _gait(index, is_near))


func _gait(index: int, is_near: bool) -> StringName:
	if not is_near:
		return &"run"
	if not _is_hound[index]:
		return &"walk"
	return &"circle_left" if _speeds[index] > 0.0 else &"circle_right"


func _do(index: int, clip: StringName) -> void:
	if _doing[index] != clip:
		_doing[index] = clip
		_walkers[index].play_animation(clip)


## Every beat is a blow to them.
func _shrink_back(weight: float) -> void:
	for index in _walkers.size():
		if _far[index] < 0.3 and index != _leaping:
			_far[index] = _BACK * weight * (0.6 + 0.4 * fposmod(index * 0.37, 1.0))


func _nearest() -> int:
	var best := -1
	var least := INF
	for index in _walkers.size():
		var away := _walkers[index].global_position.distance_to(player.global_position)
		if away < least:
			least = away
			best = index
	return best


func _strike(index: int) -> void:
	if index < 0:
		return
	_leaping = index
	var who := _walkers[index]
	var to := player.global_position
	to += (who.global_position - to).normalized() * 0.9
	_do(index, &"lunge" if _is_hound[index] else &"swing")
	Audio.sfx(&"hound_lunge" if _is_hound[index] else &"humpt_grunt", who)
	var leap := create_tween()
	leap.tween_property(who, "global_position", to, _LEAP).set_ease(Tween.EASE_IN)
	await leap.finished
	if not ring.holds(player.global_position):
		var harm := _HOUND_HARM if _is_hound[index] else _MAN_HARM
		var blow := DamageInfo.create(harm, &"bite", who, 1.0)
		blow.direction = who.global_position.direction_to(player.global_position)
		(player.get_node(^"Hurtbox") as Hurtbox).receive(blow)
		Audio.sfx(&"hound_bite", who)
	_leaping = -1
