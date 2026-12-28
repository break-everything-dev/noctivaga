class_name Wayfinder
extends Node
## Knows where Naani wants to be and how to get there: beside him on his left, out of his way, and
## in a fight behind his back. It moves nothing itself; her states ask it.

const _THINK_INTERVAL := 0.12
const _HALF_WIDTH := 0.33
## How much higher or lower than his feet her place may be.
const _MOST_STEP := 1.4
## She prefers his left. His right has to be this much better.
const _LEFT := -1.0
const _RIGHT := 1.0

@export var naani: Naani
@export var agent: NavigationAgent3D
@export var trail: Trail

## The place she is making for.
var place := Vector3.ZERO
## Seconds without getting nearer although she tries.
var stuck_for := 0.0

var _tuning: CompanionTuning
var _travel := Vector3.FORWARD
var _side := _LEFT
var _until_think := 0.0
var _is_place_open := true
var _is_way_clear := true
var _crumb := Vector3.INF
var _last_position := Vector3.ZERO


func _ready() -> void:
	_tuning = naani.tuning


## Once every tick while she follows him.
func update(player: Player, delta: float) -> void:
	trail.follow(player.global_position)
	var motion := player.locomotion.flat_velocity
	if motion.length() > 0.8:
		var weight := 1.0 - exp(-delta / _tuning.direction_time)
		_travel = _travel.slerp(motion.normalized(), weight) if _can_slerp(motion) else motion
		_travel = _travel.normalized()
	place = _find_place(player)
	_until_think -= delta
	if _until_think <= 0.0:
		_until_think = _THINK_INTERVAL
		_think(player)


func distance() -> float:
	return naani.flat_to(place).length()


## Velocity that takes her to her place and keeps her in step with him.
func velocity(player: Player, top_speed: float) -> Vector3:
	var offset := naani.flat_to(place)
	var theirs := player.locomotion.flat_velocity
	if _is_way_clear:
		return (theirs + offset * _tuning.eagerness).limit_length(top_speed)
	var goal := _next_corner(player)
	var pace := clampf(theirs.length() + offset.length() * _tuning.eagerness, 1.5, top_speed)
	return naani.flat_to(goal).normalized() * pace


## Counts how long she has been trying in vain.
func notice_progress(is_trying: bool, delta: float) -> void:
	var moved := naani.global_position.distance_to(_last_position) / delta
	_last_position = naani.global_position
	stuck_for = stuck_for + delta if is_trying and moved < 0.5 else 0.0


## Sideways step out of the line he is walking along, or zero if she is not in his way.
func step_aside(player: Player) -> Vector3:
	var motion := player.locomotion.flat_velocity
	if motion.length() < 0.6:
		return _out_of_the_picture(player)
	var ahead := motion.normalized()
	var offset := (naani.global_position - player.global_position) * Vector3(1.0, 0.0, 1.0)
	var along := offset.dot(ahead)
	var across := offset - ahead * along
	if along < -0.2 or along > _tuning.way_ahead or across.length() > _tuning.step_aside:
		return Vector3.ZERO
	var side := across.normalized() if across.length() > 0.05 else ahead.cross(Vector3.DOWN)
	return side * motion.length() * 0.9


## A spot behind him on his own trail where nobody sees her come out of the dark, or
## [constant Vector3.INF].
func hidden_return(player: Player) -> Vector3:
	var spot := trail.behind(_tuning.return_distance)
	if not spot.is_finite():
		return Vector3.INF
	var camera := player.camera.camera
	var offset := spot + Vector3.UP - camera.global_position
	var is_in_view := (-camera.global_basis.z).angle_to(offset) < deg_to_rad(62.0)
	return Vector3.INF if is_in_view else spot


# --- Workings ---


func _think(player: Player) -> void:
	_is_place_open = _is_open(player, place)
	if not _is_place_open:
		_choose_side(player)
	elif _side == _RIGHT and _is_open(player, _beside(player, _LEFT)):
		_side = _LEFT
	_is_way_clear = _is_clear(naani.global_position, place)
	if not _is_way_clear:
		_crumb = trail.next_from(naani)
		agent.target_position = place


func _find_place(player: Player) -> Vector3:
	var hunter := naani.ears.nearest_hunter()
	if hunter != null:
		var away := player.global_position - hunter.global_position
		away = (away * Vector3(1.0, 0.0, 1.0)).normalized()
		# Behind him, but a little to the side, or she would stand where the lunge ends.
		var out := away.rotated(Vector3.UP, 0.55 * -_side)
		return player.global_position + out * _tuning.shelter_distance
	if _is_place_open:
		return _beside(player, _side)
	return player.global_position - _travel * (_tuning.behind + 1.0)


func _beside(player: Player, side: float) -> Vector3:
	var right := _travel.cross(Vector3.UP)
	var back := _tuning.behind + _tuning.behind_per_speed * player.locomotion.speed()
	return player.global_position + right * side * _tuning.beside - _travel * back


func _choose_side(player: Player) -> void:
	for side: float in [_LEFT, _RIGHT]:
		if _is_open(player, _beside(player, side)):
			_side = side
			_is_place_open = true
			return


## Whether somebody could stand there: nothing solid between it and him, and ground below.
func _is_open(player: Player, spot: Vector3) -> bool:
	if not _is_clear(player.global_position, spot):
		return false
	var top := spot + Vector3.UP * _MOST_STEP
	var query := PhysicsRayQueryParameters3D.create(
		top, spot + Vector3.DOWN * _MOST_STEP, Layers.WORLD
	)
	return not naani.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Whether somebody of her width could walk straight from one point to the other.
func _is_clear(from: Vector3, to: Vector3) -> bool:
	var space := naani.get_world_3d().direct_space_state
	var side := ((to - from) * Vector3(1.0, 0.0, 1.0)).normalized().cross(Vector3.UP) * _HALF_WIDTH
	for shift: Vector3 in [Vector3.UP * 0.45 + side, Vector3.UP * 0.45 - side, Vector3.UP * 1.3]:
		var query := PhysicsRayQueryParameters3D.create(from + shift, to + shift, Layers.WORLD)
		if not space.intersect_ray(query).is_empty():
			return false
	return true


func _next_corner(player: Player) -> Vector3:
	var map := agent.get_navigation_map()
	if (
		NavigationServer3D.map_get_iteration_id(map) > 0
		and not NavigationServer3D.map_get_regions(map).is_empty()
		and not agent.is_navigation_finished()
		and stuck_for < 1.0
	):
		return agent.get_next_path_position()
	return _crumb if _crumb.is_finite() else player.global_position


## Standing between him and the camera hides him: a step to the side brings him back.
func _out_of_the_picture(player: Player) -> Vector3:
	var eye := player.camera.camera.global_position
	var line := (player.global_position - eye) * Vector3(1.0, 0.0, 1.0)
	var offset := (naani.global_position - eye) * Vector3(1.0, 0.0, 1.0)
	var along := offset.dot(line.normalized())
	if along < 0.0 or along > line.length():
		return Vector3.ZERO
	var across := offset - line.normalized() * along
	if across.length() > 0.45:
		return Vector3.ZERO
	return line.normalized().cross(Vector3.DOWN) * 1.2


func _can_slerp(motion: Vector3) -> bool:
	return _travel.dot(motion.normalized()) > -0.95
