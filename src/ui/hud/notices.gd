class_name Notices
extends Control
## Quiet news in the upper corner: the journey is saved, a Record has been found.
##
## News can wait. While a scene is played or something hunts him, and for a breath after, nothing
## new is shown.
##
## The mark for saving is the Word itself, beaten once on a small dial.

const _STAY := 3.8
const _FADE := 0.4
const _ROW := 92.0
const _DIAL := 24.0
## Seconds of peace before news is brought.
const _BREATH := 3.0


class Notice:
	var title := ""
	var detail := ""
	var age := 0.0


var _word: WordRhythm = preload("res://data/tuning/word/true.tres")
var _notices: Array[Notice] = []
var _figure := WordFigure.new()
var _is_scene := false
var _wait := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_figure.radius = _DIAL
	Events.checkpoint_reached.connect(_on_checkpoint_reached)
	Events.trouble_met.connect(func(text_id: StringName) -> void: add(tr(text_id)))
	Events.record_unlocked.connect(_on_record_unlocked)
	Events.title_entered.connect(func() -> void: _notices.clear())
	Events.cutscene_changed.connect(func(active: bool) -> void: _is_scene = active)


func _process(delta: float) -> void:
	_wait = _BREATH if _is_no_time_for_news() else maxf(_wait - delta, 0.0)
	for notice: Notice in _notices.duplicate():
		if notice.age > 0.0 or _wait <= 0.0:
			notice.age += delta
		if notice.age > _STAY:
			_notices.erase(notice)
	visible = _notices.any(func(notice: Notice) -> bool: return notice.age > 0.0)
	if visible:
		queue_redraw()


func _is_no_time_for_news() -> bool:
	if _is_scene:
		return true
	return Game.chapter != null and Game.chapter.player.hunters.is_any()


func add(title: String, detail := "") -> void:
	var notice := Notice.new()
	notice.title = title
	notice.detail = detail
	_notices.append(notice)


func _draw() -> void:
	for index in _notices.size():
		var notice := _notices[index]
		var strength := (
			clampf(notice.age / _FADE, 0.0, 1.0) * clampf((_STAY - notice.age) / _FADE, 0.0, 1.0)
		)
		_draw_notice(notice, Vector2(size.x - _DIAL * 1.5, _DIAL * 1.6 + index * _ROW), strength)


func _draw_notice(notice: Notice, middle: Vector2, strength: float) -> void:
	draw_circle(middle, _DIAL * 1.5, Color(0, 0, 0, 0.45 * strength), true, -1.0, true)
	_figure.origin = middle
	_figure.paint_line(self, 0.0, 1.0, _tint(&"line_strong", 0.8 * strength), 1.5)
	for index in _word.beats.size():
		if notice.age > _word.beats[index]:
			var share := _word.beats[index] / CallTrack.TURN
			var grow := 1.0 + 0.4 * exp(-(notice.age - _word.beats[index]) * 6.0)
			_figure.paint_mark(
				self, share, _word.weights[index], _tint(&"text", strength), true, grow
			)
	var right := middle.x - _DIAL * 2.0
	var lines: Array[Array] = [[notice.title, Look.TEXT, Look.SMALL, &"text_quiet"]]
	if not notice.detail.is_empty():
		lines.append([notice.detail, Look.DISPLAY, 34, &"text"])
	var base := middle.y + 8.0 - (lines.size() - 1) * 19.0
	for line in lines:
		var font := line[1] as Font
		var font_size := line[2] as int
		var text := line[0] as String
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at := Vector2(right - wide, base)
		var edge := Color(0, 0, 0, 0.8 * strength)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, edge)
		draw_string(
			font,
			at,
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			_tint(line[3] as StringName, strength)
		)
		base += 38.0


func _tint(id: StringName, strength: float) -> Color:
	var tint := Look.color(self, id)
	tint.a *= strength
	return tint


## Says nothing if it could not be saved: [signal Events.trouble_met] has said so.
func _on_checkpoint_reached(_id: StringName) -> void:
	if SaveGame.is_safe:
		add(tr(&"menu.saved"))


func _on_record_unlocked(id: StringName) -> void:
	add(tr(&"record.new"), RecordShelf.title_of(id))
