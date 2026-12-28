class_name AetherPresences
extends Control
## While he listens, whatever lives nearby is a soft pulse, walls or no walls. What is out of view
## glimmers at the edge.
##
## This reads the group of [AetherSource] nodes, which exists for exactly this purpose.

const _HEARD_WITHIN := 70.0
const _SIZE_AT_ONE_METRE := 1700.0
const _SIZES := Vector2(38.0, 170.0)
const _EDGE_SIZE := 40.0
const _SINK := 4.0
const _HEARTBEAT := 1.25
const _MARGIN := Vector2(74.0, 74.0)

var _depth := 0.0
var _is_listening := false
var _clock := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	Events.listening_changed.connect(func(on: bool) -> void: _is_listening = on)


func _process(delta: float) -> void:
	_clock += delta
	_depth = move_toward(_depth, 1.0 if _is_listening else 0.0, _SINK * delta)
	visible = _depth > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var frame := Rect2(_MARGIN, size - _MARGIN * 2.0)
	for node in get_tree().get_nodes_in_group(AetherSource.GROUP):
		var source := node as AetherSource
		var distance := camera.global_position.distance_to(source.global_position)
		if source.presence <= 0.0 or distance > _HEARD_WITHIN or not source.is_visible_in_tree():
			continue
		var found := ScreenCompass.locate(camera, source.global_position, frame)
		var reach := clampf(_SIZE_AT_ONE_METRE / maxf(distance, 1.0), _SIZES.x, _SIZES.y)
		if not found.is_in_view:
			reach = _EDGE_SIZE
		# Each heart keeps its own time.
		var beat := _heart(_clock / _HEARTBEAT + float(source.get_instance_id() % 97) / 97.0)
		var near := 1.0 - distance / _HEARD_WITHIN
		var tint := Look.color(self, &"aether")
		tint.a = source.presence * _depth * lerpf(0.55, 1.0, near) * lerpf(0.5, 1.0, beat)
		reach *= lerpf(0.86, 1.08, beat)
		var box := Rect2(found.at - Vector2(reach, reach), Vector2(reach, reach) * 2.0)
		draw_texture_rect(Ember.halo(), box, false, tint)


## Two soft strokes and a rest.
func _heart(time: float) -> float:
	var at := fmod(time, 1.0)
	return exp(-pow((at - 0.12) * 11.0, 2.0)) + 0.6 * exp(-pow((at - 0.36) * 10.0, 2.0))
