class_name Ember
extends Control
## The one light of the interface. It stands beside whatever is chosen and travels there when the
## choice changes, so the eye never has to search for where it is.

## Seconds to arrive, whatever the distance.
const _TRAVEL := 0.2

static var _halo: GradientTexture2D

var _target := Vector2.ZERO
var _from := Vector2.ZERO
var _share := 1.0
var _size := 7.0


func _init(ember_size := 7.0) -> void:
	_size = ember_size
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if _share < 1.0:
		_share = minf(_share + delta / _TRAVEL, 1.0)
		queue_redraw()


func _draw() -> void:
	paint(self, place(), _size)


## Where it is now, in this control's own coordinates.
func place() -> Vector2:
	# Fast at first and exact at the end.
	return _from.lerp(_target, 1.0 - pow(1.0 - _share, 3.0))


func is_at_rest() -> bool:
	return _share >= 1.0


func send_to(target: Vector2, at_once := false) -> void:
	if target == _target and not at_once:
		return
	_from = target if at_once else place()
	_target = target
	_share = 1.0 if at_once else 0.0
	queue_redraw()


## Draws an ember anywhere. On the page of Vellum it is a drop of red ink instead of a light.
static func paint(control: Control, at: Vector2, size: float, strength := 1.0) -> void:
	var shine := Look.glow(control) * strength
	if shine > 0.0:
		var reach := size * 7.0
		var tint := Look.color(control, &"ember")
		tint.a *= shine * 0.8
		var box := Rect2(at - Vector2(reach, reach), Vector2(reach, reach) * 2.0)
		control.draw_texture_rect(halo(), box, false, tint)
	var core := Look.color(control, &"ember_core")
	core.a *= strength
	control.draw_circle(at, size * 0.62, core, true, -1.0, true)


## Light around a point, white, to be tinted.
static func halo() -> GradientTexture2D:
	if _halo == null:
		var gradient := Gradient.new()
		gradient.offsets = [0.0, 0.12, 0.32, 0.62, 1.0]
		gradient.colors = [
			Color(1, 1, 1, 0.95),
			Color(1, 1, 1, 0.55),
			Color(1, 1, 1, 0.17),
			Color(1, 1, 1, 0.045),
			Color(1, 1, 1, 0.0),
		]
		_halo = GradientTexture2D.new()
		_halo.gradient = gradient
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
		_halo.width = 256
		_halo.height = 256
	return _halo
