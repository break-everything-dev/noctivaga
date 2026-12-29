class_name EchoField
extends MeshInstance3D
## Sound that draws the ground. Put one in a chapter that is dark enough to need it.
##
## Everything that makes a noise sends out a front that shows, for a while, what it touches: a
## stone far and long, a footstep one pace and hardly at all, a creature itself. The last stone
## keeps a faint trace until the next one falls, so nobody has to play from memory.

const _COUNT := 24
## Noises quieter than this (as heard radius in metres) draw nothing.
const _LEAST := 1.0

## How strongly everything is drawn. The chapter fades it with the light.
@export_range(0.0, 2.0) var strength := 1.0
@export_group("Stones")
@export var stone_reach := 0.88
@export var stone_linger := 7.5
## What stays of the latest stone.
@export_range(0.0, 1.0) var last_trace := 0.3
@export var last_trace_time := 40.0
@export_group("Steps and creatures")
@export var step_reach := 0.46
## Hard ground rings: what of a step is drawn there, against ash. It is heard farther, too.
@export var step_grounds: Dictionary[StringName, float] = {
	&"rock": 1.6, &"metal": 1.6, &"gravel": 1.3, &"shells": 1.3, &"moss": 0.8
}
@export var step_most := 9.0
@export var step_loudness := 0.5
@export var step_linger := 1.9
@export var creature_reach := 0.3
@export var creature_loudness := 0.7
@export var creature_linger := 1.6


## One sound on its way.
class Echo:
	var at := Vector3.ZERO
	var radius := 0.0
	var loudness := 0.0
	var linger := 1.0
	var trace := 0.0
	var trace_left := 0.0
	var age := 0.0

	func is_over() -> bool:
		return trace_left <= 0.0 and age > radius / 13.0 + linger


var _echoes: Array[Echo] = []
var _latest_stone: Echo
var _material: ShaderMaterial


func _ready() -> void:
	_material = material_override as ShaderMaterial
	# It covers the whole picture, wherever it is.
	custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	Events.stone_landed.connect(_on_stone_landed)
	Events.noise_made.connect(_on_noise_made)


func _process(delta: float) -> void:
	for echo: Echo in _echoes.duplicate():
		echo.age += delta
		echo.trace_left -= delta
		if echo.trace_left <= 0.0:
			echo.trace = move_toward(echo.trace, 0.0, delta * 0.2)
		if echo.is_over():
			_echoes.erase(echo)
	visible = strength > 0.0 and not _echoes.is_empty()
	if visible:
		_send()


## Draws the ground around a point as a sound there would.
func ring(at: Vector3, radius: float, loudness: float = 1.0, linger: float = 2.0) -> void:
	_add(at, radius, loudness, linger)


func _add(at: Vector3, radius: float, loudness: float, linger: float) -> Echo:
	var echo := Echo.new()
	echo.at = at
	echo.radius = radius
	echo.loudness = loudness
	echo.linger = linger
	_echoes.append(echo)
	if _echoes.size() > _COUNT:
		_echoes.remove_at(0 if _echoes[0] != _latest_stone else 1)
	return echo


func _send() -> void:
	var places := PackedVector4Array()
	var courses := PackedVector4Array()
	places.resize(_COUNT)
	courses.resize(_COUNT)
	for index in _echoes.size():
		var echo := _echoes[index]
		places[index] = Vector4(echo.at.x, echo.at.y, echo.at.z, echo.radius)
		courses[index] = Vector4(echo.age, echo.loudness, echo.linger, echo.trace)
	_material.set_shader_parameter(&"place", places)
	_material.set_shader_parameter(&"course", courses)
	_material.set_shader_parameter(&"gain", strength)


## [param radius] shrinks with every bounce, and so does what is drawn. The traces of the bounces
## of one stone stay together; the next stone wipes them.
func _on_stone_landed(at: Vector3, radius: float) -> void:
	var is_first_bounce := _latest_stone == null or radius >= _latest_stone.radius / stone_reach
	var echo := _add(at, radius * stone_reach, 1.0, stone_linger)
	if is_first_bounce:
		for older in _echoes:
			older.trace_left = 0.0
	if is_first_bounce or _latest_stone == null:
		_latest_stone = echo
		echo.trace = last_trace
		echo.trace_left = last_trace_time


func _on_noise_made(at: Vector3, radius: float, source: Node) -> void:
	if radius < _LEAST or source is Stone:
		return
	if source is Player:
		var ground := step_grounds.get((source as Player).footsteps.surface(), 1.0) as float
		_add(at, minf(radius * step_reach * ground, step_most), step_loudness, step_linger)
	else:
		_add(at, clampf(radius * creature_reach, 2.0, 7.0), creature_loudness, creature_linger)
