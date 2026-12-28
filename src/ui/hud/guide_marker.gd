class_name GuideMarker
extends Control
## The answer to "which way?": an ember that stands a few steps ahead for a moment, or a mark at
## the edge of the screen if the way lies behind.

const _STAY := 2.8
const _FADE := 0.45
const _AHEAD := 11.0
const _HEIGHT := 1.1
const _MARGIN := Vector2(150.0, 150.0)

var _place := Vector3.ZERO
var _age := INF


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	Events.guide_pulsed.connect(_on_guide_pulsed)
	Events.chapter_started.connect(func(_id: StringName) -> void: _age = INF)


func _process(delta: float) -> void:
	_age += delta
	visible = _age < _STAY
	if visible:
		queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var strength := clampf(_age / _FADE, 0.0, 1.0) * clampf((_STAY - _age) / _FADE, 0.0, 1.0)
	var found := ScreenCompass.locate(camera, _place, Rect2(_MARGIN, size - _MARGIN * 2.0))
	var ink := Look.color(self, &"text")
	ink.a *= strength
	if found.is_in_view:
		var foot := camera.unproject_position(_place - Vector3(0.0, _HEIGHT, 0.0))
		draw_line(found.at, foot, Color(ink, ink.a * 0.5), 1.5, true)
		_draw_chevron(foot, Vector2.DOWN, 9.0, ink)
	else:
		_draw_chevron(found.at + found.outward * 30.0, found.outward, 16.0, ink)
	Ember.paint(self, found.at, 8.0, strength)


func _draw_chevron(tip: Vector2, out: Vector2, reach: float, ink: Color) -> void:
	var side := out.orthogonal() * reach
	draw_polyline([tip - out * reach + side, tip, tip - out * reach - side], ink, 3.0, true)


func _on_guide_pulsed(at: Vector3, direction: Vector3) -> void:
	if direction.is_zero_approx():
		return
	_place = at + direction * _AHEAD + Vector3(0.0, _HEIGHT, 0.0)
	_age = 0.0
