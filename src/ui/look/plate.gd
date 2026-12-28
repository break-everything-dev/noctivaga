class_name Plate
extends ColorRect
## The engraved ground behind the menus, with the great dial. See plate.gdshader.

const _SHADER := preload("res://src/ui/look/plate.gdshader")
const _TURN_TIME := 0.9
const _COLORS: Array[StringName] = [&"ground", &"ground_deep", &"line", &"lip"]

var _turn := 0.0
var _shown_turn := 0.0
var _tween: Tween
var _surface := ShaderMaterial.new()


func _ready() -> void:
	_surface.shader = _SHADER
	material = _surface
	resized.connect(_fit)
	_fit()
	_paint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_paint()


## How plainly the lines are seen, from 0 to 1.
func set_engraving(amount: float) -> void:
	_surface.set_shader_parameter(&"engraving", amount)


## Turns the dial by some degrees, slowly and exactly, like a thing with weight.
func turn_by(degrees: float) -> void:
	_turn += degrees
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_turn, _shown_turn, _turn, _TURN_TIME)


func _draw() -> void:
	if size.x < size.y:
		Look.engrave(self, Vector2(size.x - 1.0, 0.0), Vector2(size.x - 1.0, size.y), true)


func _fit() -> void:
	_surface.set_shader_parameter(&"extent", size)
	# On a narrow plate the hub lies on its edge, clear of the words.
	var hub := size.x - (size.y * 0.16 if size.x > size.y else 0.0)
	_surface.set_shader_parameter(&"centre", Vector2(hub, size.y * 0.53))
	# There the graduations fall outside it, for the same reason.
	_surface.set_shader_parameter(&"radius", size.y * (0.72 if size.x > size.y else 0.86))


func _set_turn(degrees: float) -> void:
	_shown_turn = degrees
	_surface.set_shader_parameter(&"turn", degrees)


func _paint() -> void:
	for id in _COLORS:
		_surface.set_shader_parameter(id, Look.color(self, id))
	_surface.set_shader_parameter(&"metal", get_theme_constant(&"metal", Look.PALETTE) / 100.0)
