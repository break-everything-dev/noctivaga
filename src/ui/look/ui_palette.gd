class_name UiPalette
extends Resource
## The colours of one theme. Every colour the interface draws comes from here, by name.
##
## Contrast is part of the contract: [member text], [member text_quiet], [member ember_text] and
## [member alarm] keep at least 4.5:1 on [member ground] and on [member ground_deep], and
## [member line_strong] keeps 3:1. tests/ui/test_look.gd measures it.

## The plate or the page.
@export var ground := Color.BLACK
## The plate where it falls into shadow; also behind bands and lists.
@export var ground_deep := Color.BLACK
## Engraved lines that only decorate.
@export var line := Color.GRAY
## Lines that carry meaning: scales, the edges of keys, unlit marks.
@export var line_strong := Color.GRAY
## The far lip of an engraved line, which catches or loses the light.
@export var lip := Color.BLACK
@export var text := Color.WHITE
@export var text_quiet := Color.GRAY
## The one light. It is always where the player is.
@export var ember := Color.ORANGE
@export var ember_core := Color.WHITE
## The ember where it has to be read as text.
@export var ember_text := Color.ORANGE
## What the Night-Hearing hears.
@export var aether := Color.LIGHT_BLUE
## Danger and refusal. Never the only sign of either.
@export var alarm := Color.RED
## How far the ember shines: 1 on metal, 0 for ink on a page.
@export_range(0.0, 1.0) var glow := 1.0
## 1 for brushed metal, 0 for a page.
@export_range(0.0, 1.0) var metal := 1.0


## Every colour in this palette by name.
func colors() -> Dictionary[StringName, Color]:
	var found: Dictionary[StringName, Color] = {}
	for property in get_property_list():
		if property["type"] == TYPE_COLOR:
			found[StringName(property["name"] as String)] = get(property["name"] as String)
	return found


## Contrast of two colours as WCAG measures it, from 1 to 21.
static func contrast(first: Color, second: Color) -> float:
	var lighter := maxf(_luminance(first), _luminance(second))
	var darker := minf(_luminance(first), _luminance(second))
	return (lighter + 0.05) / (darker + 0.05)


static func _luminance(color: Color) -> float:
	var linear := color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b
