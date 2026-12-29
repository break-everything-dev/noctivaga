class_name ScreenVeil
extends CanvasLayer
## Fades the picture out and in, and draws the bars of a cutscene.
##
## It sits above the game and below the menus, and keeps working while the game is paused.

signal _fade_ended

const LAYER := 50
## Height of one bar as a share of the screen: turns 16:9 into about 2.2:1.
const _BAR_SHARE := 0.095

var _cover := ColorRect.new()
var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _fade: Tween
var _bars: Tween


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	for rect: ColorRect in [_top, _bottom, _cover]:
		rect.color = Color.BLACK
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(rect)
	_cover.modulate.a = 0.0
	_set_bars(0.0)


## Fades to a plain colour. Await it to know when nothing can be seen any more.
func cover(seconds: float = 0.4, color: Color = Color.BLACK) -> void:
	_cover.color = color
	await _fade_to(1.0, seconds)


func uncover(seconds: float = 0.4) -> void:
	await _fade_to(0.0, seconds)


func is_covered() -> bool:
	return _cover.modulate.a > 0.99


func letterbox(on: bool, seconds: float = 0.6) -> void:
	if _bars != null:
		_bars.kill()
	_bars = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var target := _BAR_SHARE if on else 0.0
	_bars.tween_method(_set_bars, _top.anchor_bottom, target, maxf(seconds, 0.001))


## A new fade takes over from the one before, and whoever waited for that one goes on.
func _fade_to(alpha: float, seconds: float) -> void:
	if _fade != null:
		_fade.kill()
	if seconds <= 0.0:
		_cover.modulate.a = alpha
		_fade_ended.emit()
		return
	var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fade.tween_property(_cover, "modulate:a", alpha, seconds)
	fade.finished.connect(_fade_ended.emit)
	_fade = fade
	_fade_ended.emit()
	# Those just released may have begun yet another fade, which then has the word.
	if _fade == fade:
		await _fade_ended


func _set_bars(share: float) -> void:
	_top.anchor_bottom = share
	_bottom.anchor_top = 1.0 - share
