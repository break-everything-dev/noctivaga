class_name WordRow
extends Control
## The Wanderer's own Word: a dial while he listens, and a row to tap along when the story asks the
## player to beat it himself.
##
## The hollow marks are where the beats belong. Until the first tap a light runs along them at the
## right pace, so the rhythm can be learned by watching. Taps leave solid marks where they fell.

const _DIAL_RADIUS := 50.0
const _ROW_LENGTH := 1240.0
## Size of the marks on the row; it is read at a glance while tapping.
const _ROW_UNIT := 92.0
const _UNROLL := 2.2
const _SINK := 4.0
const _VERDICT_TIME := 0.7
const _FULL_HELP := 3
## With no other help the key is shown to somebody who does not begin for so long.
const _HESITATES_AFTER := 7.0

var _word: WordRhythm = preload("res://data/tuning/word/true.tres")
var _figure := WordFigure.new()
var _rings := BeatRings.new()
var _own_voice := 0
var _depth := 0.0
var _is_listening := false
var _is_entry := false
var _has_begun := false
var _clock := 0.0
var _tempo := 1.0
## Taps and called beats: share of the figure and weight.
var _marks := PackedVector2Array()
var _is_calling := false
var _verdict_id := &""
var _verdict_age := 0.0
var _verdict_share := 0.0
var _has_failed := false
var _has_succeeded := false
var _key := PromptText.new()
## See [signal Events.word_help_changed]. Every failure gives one step of it back.
var _help := _FULL_HELP


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_figure.radius = _DIAL_RADIUS
	_figure.row_length = _ROW_LENGTH
	_figure.row_unit = _ROW_UNIT
	_key.text = "{call}"
	_key.font_size = Look.BODY
	add_child(_key)
	Events.player_ready.connect(func(player: Node3D) -> void: _own_voice = player.get_instance_id())
	Events.listening_changed.connect(func(on: bool) -> void: _is_listening = on)
	Events.word_entry_started.connect(_on_entry_started)
	Events.word_entry_tapped.connect(_on_entry_tapped)
	Events.word_entry_finished.connect(_on_entry_finished)
	Events.word_entry_left.connect(func() -> void: _is_entry = false)
	Events.word_help_changed.connect(_on_help_changed)
	Events.aether_call.connect(_on_aether_call)
	Events.aether_beat.connect(_on_aether_beat)
	Events.chapter_started.connect(func(_id: StringName) -> void: _forget())


func _process(delta: float) -> void:
	var is_wanted := _is_listening or _is_entry
	_depth = move_toward(_depth, 1.0 if is_wanted else 0.0, _SINK * delta)
	# The row stays open until it has faded, so that it is never seen folding up in a hurry.
	var is_open := _is_entry and not _has_succeeded
	if is_open or _depth <= 0.0 or _is_listening:
		var target := 0.0 if is_open else 1.0
		_figure.bend = move_toward(_figure.bend, target, _UNROLL * delta)
	_clock += delta
	_verdict_age += delta
	_rings.tick(delta)
	if _is_calling and _clock > CallTrack.TURN:
		_is_calling = false
		_marks.clear()
	visible = _depth > 0.0
	if visible:
		_key.position = _key_place()
		_key.modulate.a = _depth * _key_strength()
		queue_redraw()


## Beats marked so far in this attempt.
func taps() -> int:
	return _marks.size()


func _draw() -> void:
	_figure.origin = size / 2.0
	if _help >= 1:
		_rings.paint(self, _figure.origin, _tint(&"aether", 1.0))
	var open := 1.0 - _figure.bend
	if _help >= 1 or not _is_entry:
		_draw_backing(open)
		var to := lerpf(1.0, 0.56, _eased(open))
		_figure.paint_line(self, -0.03 * open, to, _tint(&"line_strong", 0.9), 2.0)
	for index in _word.beats.size() if _help >= 2 else 0:
		var share := _word.beats[index] / CallTrack.TURN
		if open > 0.5:
			_draw_window(index, (open - 0.5) * 2.0)
		_figure.paint_mark(self, share, _word.weights[index], _tint(&"line_strong", 1.0), false)
	if _help >= 2:
		_draw_running_light()
	var ink := &"alarm" if _has_failed else &"text"
	for mark in _marks:
		_figure.paint_mark(self, mark.x, mark.y, _tint(ink, 1.0), true)
	if open > 0.6 and _help >= _FULL_HELP:
		_draw_words((open - 0.6) / 0.4)


func _draw_backing(open: float) -> void:
	var tint := Color(0, 0, 0, 0.5 * _depth)
	if open < 0.5:
		draw_circle(
			_figure.origin,
			_DIAL_RADIUS * 1.5,
			Color(tint, tint.a * (1.0 - open * 2.0)),
			true,
			-1,
			true
		)
	if open > 0.3:
		var box := Rect2(_figure.origin, Vector2.ZERO).grow_individual(390.0, 54.0, 330.0, 76.0)
		Look.draw_shadow(self, box, tint.a * (open - 0.3) / 0.7)


## Those who play by eye keep all of it.
func _on_help_changed(level: int) -> void:
	_help = _FULL_HELP if Settings.get_value(&"interface.captions") else level


## A bracket under the mark: a tap anywhere above it is in time.
func _draw_window(index: int, strength: float) -> void:
	var share := _word.beats[index] / CallTrack.TURN
	var half := WordEntry.tolerance(_word, index, Balance.word_window()) / CallTrack.TURN
	var y := 34.0
	var from := _figure.point(share - half, -y)
	var to := _figure.point(share + half, -y)
	draw_line(from, to, _tint(&"line_strong", 0.8 * strength), 1.5, true)
	for end: Vector2 in [from, to]:
		draw_line(end, end - Vector2(0, 6), _tint(&"line_strong", 0.8 * strength), 1.5, true)


## Shows the pace before the first tap, and the present moment after it.
func _draw_running_light() -> void:
	if _has_failed or not (_is_entry or _is_calling):
		return
	var time := _clock / _tempo
	if _is_entry and not _has_begun:
		time = fmod(_clock, CallTrack.TURN)
		for index in _word.beats.size():
			var since := time - _word.beats[index]
			if since >= 0.0 and since < 0.5:
				var share := _word.beats[index] / CallTrack.TURN
				var ghost := _tint(&"ember", (1.0 - since / 0.5) * 0.8)
				_figure.paint_mark(
					self, share, _word.weights[index], ghost, true, 1.0 + since * 0.5
				)
	var at := time / CallTrack.TURN
	if at > lerpf(1.0, 0.56, 1.0 - _figure.bend):
		return
	Ember.paint(self, _figure.point(at), 6.0, _depth)


func _draw_words(strength: float) -> void:
	var names: Array[StringName] = []
	for weight in _word.weights:
		names.append(&"rhythm.heavy" if weight > 0.7 else &"rhythm.light")
	for index in names.size():
		_write(tr(names[index]), _word.beats[index] / CallTrack.TURN, 76.0, &"text", strength)
	# The first gap is twice as long as the others, and that is what people get wrong.
	var pause := (_word.beats[0] + _word.beats[1]) / 2.0 / CallTrack.TURN
	_write(tr(&"rhythm.wait"), pause, 76.0, &"text_quiet", strength)
	if _verdict_id != &"" and _verdict_age < _VERDICT_TIME:
		var fade := 1.0 - _verdict_age / _VERDICT_TIME
		_write(tr(_verdict_id), _verdict_share, -58.0, &"text", minf(fade * 3.0, 1.0) * strength)


func _write(text: String, share: float, down: float, color_id: StringName, strength: float) -> void:
	var wide := Look.TEXT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL).x
	draw_string(
		Look.TEXT,
		_figure.point(share, -down) - Vector2(wide / 2.0, 0.0),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		Look.SMALL,
		_tint(color_id, strength)
	)


func _key_strength() -> float:
	if _help >= 1 or not _is_entry:
		return 1.0
	if _help < 0 or _has_begun:
		return 0.0
	return clampf(_clock - _HESITATES_AFTER, 0.0, 1.0)


## Beside the dial, or before the first mark of the row.
func _key_place() -> Vector2:
	var open := _eased(1.0 - _figure.bend)
	_key.size = Vector2(120.0, _key.get_minimum_size().y)
	var beside_dial := Vector2(_DIAL_RADIUS * 1.5 + 14.0 - 34.0, -_key.size.y / 2.0)
	var before_row := Vector2(-_ROW_LENGTH * 0.25 - 150.0, -_key.size.y / 2.0)
	return size / 2.0 + beside_dial.lerp(before_row, open)


func _eased(share: float) -> float:
	return smoothstep(0.0, 1.0, share)


func _tint(id: StringName, strength: float) -> Color:
	var tint := Look.color(self, id)
	tint.a *= strength * _depth
	return tint


func _on_entry_started(rhythm: WordRhythm) -> void:
	_word = rhythm
	_is_entry = true
	_has_begun = false
	_has_failed = false
	_has_succeeded = false
	_is_calling = false
	_clock = 0.0
	_tempo = 1.0
	_marks.clear()


func _on_entry_tapped(index: int, offset: float, accepted: bool) -> void:
	if index == 0:
		_has_begun = true
		_clock = 0.0
	elif index == 1 and accepted:
		# The same freedom of tempo that the judge gives, so the light keeps to his pace.
		var gap := _word.beats[1] + offset
		_tempo = clampf(
			gap / _word.beats[1], 1.0 - WordEntry.TEMPO_FREEDOM, 1.0 + WordEntry.TEMPO_FREEDOM
		)
		offset = gap - _word.beats[1] * _tempo
		_clock = gap
	var share := (_word.beats[index] + offset / _tempo) / CallTrack.TURN
	_marks.append(Vector2(share, _word.weights[index]))
	_verdict_share = share
	if accepted:
		# Small ones here: the marks and the light must stay easy to see.
		_rings.start = 24.0
		_rings.reach = 80.0
		_rings.add(_word.weights[index], _figure.point(share) - _figure.origin)
	_verdict_age = 0.0
	if accepted:
		_verdict_id = &"rhythm.good"
	else:
		_verdict_id = &"rhythm.late" if offset > 0.0 else &"rhythm.early"


func _on_entry_finished(success: bool) -> void:
	if not success:
		_help = mini(_help + 1, _FULL_HELP)
	_has_failed = not success
	_has_succeeded = success
	if success:
		_is_entry = false


func _on_aether_call(_at: Vector3, _kind: StringName, source: Node) -> void:
	if source != null and source.get_instance_id() == _own_voice:
		_is_calling = true
		_clock = 0.0
		_tempo = 1.0
		_marks.clear()


func _on_aether_beat(_at: Vector3, weight: float, source: Node) -> void:
	if _is_calling and source != null and source.get_instance_id() == _own_voice:
		_marks.append(Vector2(_clock / CallTrack.TURN, weight))
		_rings.start = _DIAL_RADIUS * 1.2
		_rings.reach = 150.0
		_rings.add(weight)


func _forget() -> void:
	_is_entry = false
	_is_calling = false
	_is_listening = false
	_has_failed = false
	_depth = 0.0
	_figure.bend = 1.0
	_marks.clear()
