class_name ClassicDisplay
extends Control
## Vigour, charge and breath as three engraved scales, for players who want to see them.

const _LENGTH := 260.0
const _ROW := 40.0
const _DEFAULT_CHARGE := 100.0
const _SEGMENTS := 8

var _vigour := 1.0
var _charge := _DEFAULT_CHARGE
var _breath := 1.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	Events.vigour_changed.connect(_on_changed.bind(&"_vigour"))
	Events.stamina_changed.connect(_on_changed.bind(&"_breath"))
	Events.diskos_changed.connect(
		func(charge: float, _spinning: bool) -> void: _on_changed(charge, &"_charge")
	)
	Events.player_ready.connect(_on_player_ready)
	Settings.changed.connect(_on_setting_changed)
	Events.title_entered.connect(hide)
	hide()


func _draw() -> void:
	# Names stand in one column as wide as the widest of them.
	var names: PackedStringArray = [tr(&"hud.vigour"), tr(&"hud.charge"), tr(&"hud.breath")]
	var column := 0.0
	for text in names:
		column = maxf(
			column, Look.TEXT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.SMALL).x
		)
	var box := Rect2(0, 0, column + _LENGTH + 44.0, _ROW * 3.0 + 12.0)
	draw_rect(box, Color(0, 0, 0, 0.42))
	var values: PackedFloat32Array = [_vigour, _charge / _DEFAULT_CHARGE, _breath]
	for row in 3:
		var y := 6.0 + _ROW * (row + 0.5)
		var ink := Look.color(self, &"text")
		draw_string(
			Look.TEXT,
			Vector2(14.0, y + 8.0),
			names[row],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			Look.SMALL,
			ink
		)
		var parts := _SEGMENTS if row == 1 else 1
		_draw_scale(Vector2(column + 30.0, y), clampf(values[row], 0.0, 1.0), parts)


func _draw_scale(from: Vector2, value: float, parts: int) -> void:
	var gap := 5.0 if parts > 1 else 0.0
	var long := (_LENGTH - gap * (parts - 1)) / parts
	for part in parts:
		var x := from.x + part * (long + gap)
		var full := clampf(value * parts - part, 0.0, 1.0)
		var slot := Rect2(x, from.y - 5.0, long, 10.0)
		draw_rect(slot, Look.color(self, &"line_strong"), false, 1.5)
		# Low vigour is said twice: the bar is short, and it is hatched.
		var tint := Look.color(self, &"alarm" if value < 0.3 and parts == 1 else &"text")
		draw_rect(Rect2(slot.position, Vector2(long * full, 10.0)), tint)
	draw_line(
		from + Vector2(_LENGTH * 0.3, 5),
		from + Vector2(_LENGTH * 0.3, 11),
		Look.color(self, &"line_strong"),
		1.5
	)


func _on_changed(value: float, field: StringName) -> void:
	set(field, value)
	queue_redraw()


func _on_player_ready(_player: Node3D) -> void:
	_vigour = 1.0
	_charge = _DEFAULT_CHARGE
	_breath = 1.0
	visible = Settings.get_value(&"game.classic_hud")


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == &"game.classic_hud":
		visible = value and Game.chapter != null
