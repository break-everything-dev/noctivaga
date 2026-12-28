class_name WordmarkCard
extends FadingControl
## The name of the game over the picture, once, at the end of the prologue. The light above it is
## the one that is already in the picture.

const _WIDTH_SHARE := 0.6
const _WIDEST := 1240.0

var _left := 0.0
var _mark := Wordmark.new()


func _ready() -> void:
	super()
	fade_time = 1.6
	_mark.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_mark)
	resized.connect(_fit)
	Events.wordmark_requested.connect(begin)


func _process(delta: float) -> void:
	super(delta)
	_left -= delta
	if _left <= fade_time:
		leave()


func begin(seconds: float) -> void:
	_left = maxf(seconds, fade_time * 2.0)
	_mark.tint = Look.color(self, &"text")
	_fit()
	appear()


func _fit() -> void:
	var wide := minf(size.x * _WIDTH_SHARE, _WIDEST)
	var margin := (size.x - wide) / 2.0
	_mark.offset_left = margin
	_mark.offset_right = -margin
