class_name Picture
extends RefCounted
## What every camera of the game shares: at present, the brightness the player chose.
##
## Brightness is camera exposure and not a filter on top, so dark scenes gain light without
## turning grey, and no environment has to know about it.

static var _attributes: CameraAttributesPractical


## Give this to every camera that can fill the screen.
static func attributes() -> CameraAttributesPractical:
	if _attributes == null:
		_attributes = CameraAttributesPractical.new()
		_follow_brightness(&"video.brightness", Settings.get_value(&"video.brightness"))
		Settings.changed.connect(_follow_brightness)
	return _attributes


static func _follow_brightness(key: StringName, value: Variant) -> void:
	if key == &"video.brightness":
		# Squared, because the eye judges brightness roughly by the root of the light.
		_attributes.exposure_multiplier = (value as float) * (value as float)
