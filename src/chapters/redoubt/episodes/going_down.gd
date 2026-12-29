class_name LiftRide
extends Episode
## Eight miles down. Floor after floor of lamplight goes by.

const _SECONDS := 13.0
const _FLOOR := 0.62

@export var cage: Node3D
@export var inside: Marker3D
@export var passing: OmniLight3D
@export var travel := Vector2(5.5, -4.0)

var _is_moving := false
var _time := 0.0


func ride() -> void:
	var player := chapter.player
	Game.veil.cover(0.6)
	await chapter.pause_for(0.7)
	player.place_at(inside.global_transform)
	_is_moving = true
	var hum := Audio.loop(&"lift_ride", cage)
	Game.veil.uncover(0.8)
	await chapter.pause_for(2.2)
	Speech.bark_next(&"idle_redoubt", player)
	await chapter.pause_for(_SECONDS - 3.4)
	Audio.sfx(&"lift_stop", cage)
	Game.veil.cover(1.0)
	await chapter.pause_for(1.2)
	_is_moving = false
	if hum != null:
		hum.queue_free()


func _process(delta: float) -> void:
	passing.visible = _is_moving
	if not _is_moving:
		return
	# Slow off the mark, slow to stop.
	_time += delta
	var share := fposmod(_time / _FLOOR, 1.0)
	passing.position.y = lerpf(travel.y, travel.x, share)
	passing.light_energy = 2.6 * sin(share * PI)
