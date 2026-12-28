class_name LightField
extends RefCounted
## Tells how lit a point is, from 0 (dark) to 1 (fully lit).
##
## This is the truth for stealth. It adds up every [LightSource3D] with one ray each for shadow,
## and remembers answers for a tenth of a second because many creatures ask about the same player.

const CACHE_SECONDS := 0.1
## Points closer together than this share an answer.
const _CELL := 0.5
## Contributions below this are not worth a ray.
const _NEGLIGIBLE := 0.01

## Light that is everywhere, such as daylight in the prologue. Chapters set it.
static var ambient := 0.0

static var _cache: Dictionary[Vector3i, float] = {}
static var _cache_frame := 0


static func exposure_at(point: Vector3) -> float:
	var frame := Engine.get_physics_frames()
	if frame - _cache_frame >= roundi(CACHE_SECONDS * Engine.physics_ticks_per_second):
		_cache.clear()
		_cache_frame = frame
	var cell := Vector3i((point / _CELL).round())
	if not _cache.has(cell):
		_cache[cell] = _measure(point)
	return _cache[cell]


## Forgets remembered answers. Call after moving lights in one step, for example on a retry.
static func clear_cache() -> void:
	_cache.clear()


## The source that lights [param point] the most, or null in the dark: what a creature drawn to
## light walks to, and what one that fears it backs away from.
static func brightest_at(point: Vector3) -> LightSource3D:
	var best: LightSource3D = null
	var best_light := _NEGLIGIBLE
	for source in _sources():
		var light := source.reach(source.global_position.distance_to(point))
		if source.attracts and light > best_light and not _is_blocked(source, point):
			best = source
			best_light = light
	return best


static func _measure(point: Vector3) -> float:
	var total := ambient
	for source in _sources():
		var light := source.reach(source.global_position.distance_to(point))
		if light > _NEGLIGIBLE and not _is_blocked(source, point):
			total += light
	return clampf(total, 0.0, 1.0)


static func _is_blocked(source: LightSource3D, point: Vector3) -> bool:
	var space := source.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(source.global_position, point, Layers.WORLD)
	return not space.intersect_ray(query).is_empty()


static func _sources() -> Array[LightSource3D]:
	var sources: Array[LightSource3D] = []
	sources.assign((Engine.get_main_loop() as SceneTree).get_nodes_in_group(LightSource3D.GROUP))
	return sources
