class_name ListeningOverlay
extends Control
## What the Night-Hearing looks like: calls as dials that fill beat by beat, rings that travel out
## from them, and an engraved edge that shows where to turn.
##
## It shows exactly what can be heard and never says whether a call is true. The player compares its
## figure with his own dial below ([WordRow]); that is the game's one puzzle, solved here by eye.

const _RADIUS := 54.0
const _RING_LIFE := 1.5
const _RING_REACH := 190.0
const _MARGIN := Vector2(130.0, 130.0)
const _EDGE_MARKS := 144
const _SINK := 4.0

var _calls: Dictionary[int, CallTrack] = {}
var _own_voice := 0
var _depth := 0.0
var _is_listening := false
var _figure := WordFigure.new()
var _edge: EdgePath


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_figure.radius = _RADIUS
	Events.player_ready.connect(func(player: Node3D) -> void: _own_voice = player.get_instance_id())
	Events.listening_changed.connect(func(on: bool) -> void: _is_listening = on)
	Events.aether_call.connect(_on_aether_call)
	Events.aether_beat.connect(_on_aether_beat)
	Events.chapter_started.connect(func(_id: StringName) -> void: _forget())


func _process(delta: float) -> void:
	_depth = move_toward(_depth, 1.0 if _is_listening else 0.0, _SINK * delta)
	for id: int in _calls.keys():
		_calls[id].tick(delta, _RING_LIFE)
		if _calls[id].is_over():
			_calls.erase(id)
	_place_calls(delta)
	visible = _depth > 0.0
	if visible:
		queue_redraw()


## What has been heard of a caller so far, or null.
func figure_of(source: Node) -> CallTrack:
	return _calls.get(source.get_instance_id())


func _draw() -> void:
	_draw_edge()
	for call: CallTrack in _calls.values():
		if call.shown_at != Vector2.INF:
			_draw_rings(call)
	for call: CallTrack in _calls.values():
		if call.shown_at != Vector2.INF:
			_draw_dial(call)


## Graduated like an instrument, longest at the four quarters.
func _draw_edge() -> void:
	var frame := _frame().grow(64.0)
	if _edge == null or _edge.frame != frame:
		_edge = EdgePath.new(frame)
	for index in _EDGE_MARKS:
		var long := 5.0
		if index % (_EDGE_MARKS / 4) == 0:
			long = 22.0
		elif index % 6 == 0:
			long = 11.0
		var distance := _edge.length * index / _EDGE_MARKS
		var from := _edge.at(distance)
		draw_line(from, from + _edge.inward(distance) * long, _tint(&"line_strong", 0.6), 1.5, true)


func _draw_rings(call: CallTrack) -> void:
	for ring in call.rings:
		var share := ring.x / _RING_LIFE
		var strength := (1.0 - share) * (1.0 - share) * call.opacity()
		var is_heavy := ring.y > 0.7
		var reach := _RADIUS * 1.5 + _RING_REACH * (1.0 - pow(1.0 - share, 2.0))
		var width := lerpf(9.0, 3.0, share) if is_heavy else lerpf(2.5, 1.0, share)
		draw_circle(call.shown_at, reach, _tint(&"aether", strength * 0.85), false, width, true)


func _draw_dial(call: CallTrack) -> void:
	var strength := call.opacity()
	_figure.origin = call.shown_at
	draw_circle(
		call.shown_at, _RADIUS * 1.42, Color(0, 0, 0, 0.5 * strength * _depth), true, -1, true
	)
	_figure.paint_line(self, 0.0, 1.0, _tint(&"line_strong", 0.5 * strength), 1.0)
	var ripple := 3.4 if call.is_mute else 0.0
	_figure.paint_line(
		self, 0.0, call.sweep(), _tint(&"aether", strength), 2.5, ripple, call.age * 5.0
	)
	for beat in call.beats:
		# A mark lands a little large and settles.
		var grow := 1.0 + 0.5 * exp(-(call.age - beat.x) * 7.0)
		var share := beat.x / CallTrack.TURN
		if share <= 1.0:
			_figure.paint_mark(self, share, beat.y, _tint(&"text", strength), true, grow)
	if call.age < CallTrack.TURN:
		draw_circle(_figure.point(call.sweep()), 4.5, _tint(&"text", strength), true, -1.0, true)
	if call.shown_outward != Vector2.ZERO:
		_draw_tongue(call, strength)


## Out of view: a tongue on the rim says which way to turn.
func _draw_tongue(call: CallTrack, strength: float) -> void:
	var out := call.shown_outward
	var side := out.orthogonal() * 13.0
	var root := call.shown_at + out * _RADIUS * 1.5
	draw_colored_polygon([root + side, root + out * 22.0, root - side], _tint(&"aether", strength))


func _place_calls(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for call: CallTrack in _calls.values():
		var found := ScreenCompass.locate(camera, call.place, _frame())
		if call.shown_at == Vector2.INF:
			call.shown_at = found.at
		call.shown_at = call.shown_at.lerp(found.at, 1.0 - exp(-14.0 * delta))
		call.shown_outward = Vector2.ZERO if found.is_in_view else found.outward


## The part of the screen in which dials may stand: clear of the edge and of the subtitles.
func _frame() -> Rect2:
	return Rect2(_MARGIN, size - _MARGIN * 2.0)


func _tint(id: StringName, strength: float) -> Color:
	var tint := Look.color(self, id)
	tint.a *= strength * _depth
	return tint


func _on_aether_call(at: Vector3, kind: StringName, source: Node) -> void:
	if source == null or source.get_instance_id() == _own_voice:
		return
	var call := CallTrack.new()
	call.place = at
	call.is_mute = kind == &"mute"
	_calls[source.get_instance_id()] = call


func _on_aether_beat(at: Vector3, weight: float, source: Node) -> void:
	var id := source.get_instance_id() if source != null else 0
	if id == _own_voice:
		return
	if not _calls.has(id):
		# A beat without an announced call, such as a stone knocked on rock.
		_calls[id] = CallTrack.new()
	_calls[id].place = at
	_calls[id].beat(weight)


func _forget() -> void:
	_calls.clear()
	_is_listening = false
	_depth = 0.0
