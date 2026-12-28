class_name AwarenessEdge
extends Control
## Something has noticed him: fine needles tremble at the edge of the screen on that side, longer
## and closer together the surer it is. In the strong form a sign says how sure in one, two or three
## strokes.

const _NEEDLES := 30
## Pixels between two needles, from far away to upon him.
const _GAPS := Vector2(34.0, 19.0)
const _RISE := 2.6
const _SURE: Dictionary[Senses.Awareness, float] = {
	Senses.Awareness.UNAWARE: 0.0,
	Senses.Awareness.UNEASY: 0.38,
	Senses.Awareness.SEEKING: 0.68,
	Senses.Awareness.HUNTING: 1.0,
	Senses.Awareness.RETURNING: 0.22,
}


class Onlooker:
	var creature: Node3D
	var state := Senses.Awareness.UNAWARE
	var strength := 0.0
	var turn := 0.0


var _watchers: Dictionary[int, Onlooker] = {}
var _clock := 0.0
var _edge: EdgePath


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	Events.awareness_changed.connect(_on_awareness_changed)
	Events.chapter_started.connect(func(_id: StringName) -> void: _watchers.clear())


func _process(delta: float) -> void:
	_clock += delta
	var camera := get_viewport().get_camera_3d()
	for id: int in _watchers.keys():
		var watcher := _watchers[id]
		var is_there := is_instance_valid(watcher.creature) and watcher.creature.is_inside_tree()
		var target := _SURE[watcher.state] if is_there else 0.0
		watcher.strength = move_toward(watcher.strength, target, _RISE * delta)
		if watcher.strength <= 0.0 and target <= 0.0:
			_watchers.erase(id)
		elif is_there and camera != null:
			var seen := camera.global_transform.affine_inverse() * watcher.creature.global_position
			watcher.turn = atan2(seen.x, -seen.z)
	visible = not _watchers.is_empty() and _mode() != "off"
	if visible:
		queue_redraw()


func _draw() -> void:
	for watcher: Onlooker in _watchers.values():
		_draw_needles(watcher)
		if _mode() == "strong":
			_draw_sign(watcher)


func _draw_needles(watcher: Onlooker) -> void:
	var is_strong := _mode() == "strong"
	var frame := Rect2(Vector2.ZERO, size).grow(-3.0)
	if _edge == null or _edge.frame != frame:
		_edge = EdgePath.new(frame)
	var middle := _edge.distance_of(watcher.turn)
	var gap := lerpf(_GAPS.x, _GAPS.y, watcher.strength)
	var ink := Look.color(self, &"alarm" if watcher.state == Senses.Awareness.HUNTING else &"text")
	# With flashes turned down the needles still stand there, but they no longer tremble.
	var unrest := Settings.get_value(&"comfort.flashes") as float
	for index in _NEEDLES:
		var across := (index + 0.5) / _NEEDLES * 2.0 - 1.0
		var near := exp(-across * across * 3.2) * watcher.strength
		var shiver := sin(_clock * (17.0 + index % 5 * 3.0) + index * 2.4) * 0.5 + 0.5
		var long := near * (150.0 if is_strong else 96.0) * lerpf(0.75, 0.45 + 0.6 * shiver, unrest)
		var distance := middle + (index - _NEEDLES / 2.0) * gap
		var root := _edge.at(distance)
		var inward := _edge.inward(distance)
		var tint := Color(ink, near * (1.0 if is_strong else 0.72))
		draw_polyline_colors(
			[root, root + inward * long], [tint, Color(tint, 0.0)], 4.0 if is_strong else 2.0, true
		)


func _draw_sign(watcher: Onlooker) -> void:
	var strokes := 1
	if watcher.state == Senses.Awareness.SEEKING:
		strokes = 2
	elif watcher.state == Senses.Awareness.HUNTING:
		strokes = 3
	var at := ScreenCompass.edge_point(watcher.turn, Rect2(Vector2.ZERO, size).grow(-86.0))
	var out := (at - size / 2.0).normalized()
	var ink := Color(Look.color(self, &"text"), clampf(watcher.strength * 2.0, 0.0, 1.0))
	draw_circle(at, 34.0, Color(0, 0, 0, 0.55 * ink.a), true, -1.0, true)
	for stroke in strokes:
		var tip := at + out * (16.0 - 13.0 * stroke + 6.0 * (strokes - 1))
		var side := out.orthogonal() * 15.0
		draw_polyline([tip - out * 11.0 + side, tip, tip - out * 11.0 - side], ink, 4.0, true)


func _mode() -> String:
	return Settings.get_value(&"game.awareness_indicator")


func _on_awareness_changed(creature: Node3D, state: Senses.Awareness) -> void:
	var id := creature.get_instance_id()
	if not _watchers.has(id):
		_watchers[id] = Onlooker.new()
		_watchers[id].creature = creature
	_watchers[id].state = state
