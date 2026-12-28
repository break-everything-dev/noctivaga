class_name BrinkWarning
extends Node
## The rim crumbles before he steps over it.
##
## Looks a little ahead of him on the [Region]. Where the ground falls away, pebbles break loose,
## the rim is drawn by their rattle, and nothing answers from below. Also draws the outline of a
## pit that has just swallowed a stone, so that silence has a shape.

## Metres ahead at which the rim gives a warning, and the drop that counts as one.
const _REACH := 1.9
const _DROP := 5.0
const _BETWEEN := 0.8
const _FEELERS := 7

@export var region: Region
@export var echo: EchoField
@export var dust: GPUParticles3D

var player: Player

var _ready_in := 0.0


func _ready() -> void:
	Events.player_ready.connect(func(who: Node3D) -> void: player = who as Player)
	Events.stone_lost.connect(_on_stone_lost)


func _physics_process(delta: float) -> void:
	_ready_in -= delta
	if player == null or _ready_in > 0.0 or player.is_locked() or not player.is_on_floor():
		return
	var heading := player.locomotion.flat_velocity
	if heading.length() < 0.3:
		return
	var rim := _rim_ahead(player.global_position, heading.normalized())
	if rim.is_finite():
		_crumble(rim)


## The nearest point of a drop in front of him, or infinity.
func _rim_ahead(from: Vector3, heading: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_distance := INF
	for index in _FEELERS:
		var angle := lerpf(-1.1, 1.1, float(index) / (_FEELERS - 1))
		var way := heading.rotated(Vector3.UP, angle)
		var distance := 0.6
		while distance <= _REACH and distance < best_distance:
			var point := from + way * distance
			if from.y - region.height_at(point) > _DROP:
				best = point
				best_distance = distance
				break
			distance += 0.3
	if best.is_finite():
		best.y = from.y
	return best


func _crumble(rim: Vector3) -> void:
	_ready_in = _BETWEEN
	Audio.sfx(&"rim_crumbles", rim)
	Input.start_joy_vibration(0, 0.35, 0.1, 0.18)
	echo.ring(rim, 3.6, 0.95, 1.4)
	if dust != null:
		dust.global_position = rim
		dust.restart()


func _on_stone_lost(at: Vector3) -> void:
	var rim := _rim_around(at)
	if rim.w > 0.0:
		await get_tree().create_timer(0.35, false).timeout
		if is_inside_tree():
			echo.ring(Vector3(rim.x, rim.y, rim.z), rim.w, 0.5, 5.0)


## Middle, height (y) and radius (w) of the hole a stone fell into.
func _rim_around(at: Vector3) -> Vector4:
	var floor_height := region.height_at(at)
	var top := -INF
	var width := 0.0
	for index in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * index / 12.0)
		for step in range(1, 30):
			var point := at + way * step * 0.7
			var height := region.height_at(point)
			if height - floor_height > 24.0:
				top = maxf(top, height)
				width = maxf(width, step * 0.7)
				break
	if not is_finite(top):
		return Vector4.ZERO
	return Vector4(at.x, top, at.z, width + 5.0)
