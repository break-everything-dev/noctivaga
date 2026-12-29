class_name LooseStone
extends MeshInstance3D
## A stone that his foot sends over the rim. It rolls, it is gone, and nothing is ever heard of it.

const _ROLLS := 2.3
const _KNOCKS := 3
const _DROP := 1.5
const _FALLS_FOR := 1.1
const _LONGEST := 14.0


func _ready() -> void:
	visible = false


## Rolls from [param from] along [param way] to where the ground falls away, and over.
func go_over(from: Vector3, way: Vector3) -> void:
	var region := Region.at(get_tree(), from)
	var rim := from
	while rim.distance_to(from) < _LONGEST and from.y - region.height_at(rim) < _DROP:
		rim += way * 0.25
	var reach := (rim - from).dot(way)
	var half := get_aabb().size.y * scale.y * 0.5
	visible = true
	for knock in _KNOCKS:
		get_tree().create_timer(knock * _ROLLS * 0.3, false, true).timeout.connect(
			func() -> void: Audio.sfx(&"stone_knock_light", global_position, -8.0 - 4.0 * knock)
		)
	var roll := create_tween()
	roll.tween_method(
		func(share: float) -> void:
			var there := from + way * reach * share
			there.y = region.height_at(there) + half
			global_position = there
			rotation.x = -reach * share / maxf(half, 0.02),
		0.0,
		1.0,
		_ROLLS
	)
	await roll.finished
	var edge := global_position
	var fall := create_tween()
	fall.tween_method(
		func(time: float) -> void:
			global_position = edge + way * 1.4 * time + Vector3.DOWN * 4.9 * time * time,
		0.0,
		_FALLS_FOR,
		_FALLS_FOR
	)
	await fall.finished
	visible = false
