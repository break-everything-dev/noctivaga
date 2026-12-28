class_name Look
extends RefCounted
## Typefaces, sizes, colours and themes: the one place that knows how the interface looks.
##
## Controls ask for a colour with [method color] and get it from the theme above them, so one
## control can stand on the metal of Night or on the page of Vellum without knowing which.
## docs/UI.md explains the thinking.

## Cut in 1911, a year before the novel. For titles, names of things and long reading.
const DISPLAY: Font = preload("res://assets/fonts/goudy_bookletter_1911.ttf")
## For everything that must be read quickly.
const TEXT: Font = preload("res://assets/fonts/proza_libre_regular.ttf")
const TEXT_STRONG: Font = preload("res://assets/fonts/proza_libre_semibold.ttf")
const TEXT_SLANTED: Font = preload("res://assets/fonts/proza_libre_italic.ttf")

## Type sizes on the 1920x1080 canvas. Nothing is ever smaller than SMALL.
const SMALL := 24
const BODY := 28
const READING := 35
const ITEM := 42
const HEADING := 64
const GREAT := 104

## Seconds. Slow and exact: nothing bounces, nothing overshoots.
const QUICK := 0.16
const CALM := 0.32
const SLOW := 0.8

const PALETTE := &"Palette"

const _NIGHT := preload("res://assets/ui/night.tres")
const _VELLUM := preload("res://assets/ui/vellum.tres")

static var _themes: Dictionary[UiPalette, Theme] = {}


## The dark theme. Everything drawn over the game itself uses it, whatever the player chose.
static func night() -> Theme:
	return _theme_of(_NIGHT)


static func vellum() -> Theme:
	return _theme_of(_VELLUM)


## The theme the player chose for the menus.
static func chosen() -> Theme:
	return vellum() if is_vellum() else night()


static func is_vellum() -> bool:
	var choice := Settings.get_value(&"interface.theme") as String
	if choice == "system":
		return DisplayServer.is_dark_mode_supported() and not DisplayServer.is_dark_mode()
	return choice == "vellum"


static func color(control: Control, id: StringName) -> Color:
	return control.get_theme_color(id, PALETTE)


## How far the ember shines here, from 0 to 1.
static func glow(control: Control) -> float:
	return control.get_theme_constant(&"glow", PALETTE) / 100.0


## The largest size up to [param wanted] at which [param text] fits into [param width], but never
## below [constant SMALL]. Longer languages get smaller titles, not broken ones.
static func fitting_size(font: Font, text: String, wanted: int, width: float) -> int:
	var natural := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, wanted).x
	if natural <= width or natural <= 0.0:
		return wanted
	return clampi(floori(wanted * width / natural), mini(SMALL, wanted), wanted)


## An engraved line: the cut, and the lip beside it that catches the light.
static func engrave(control: Control, from: Vector2, to: Vector2, strong := false) -> void:
	var beside := (to - from).orthogonal().normalized()
	control.draw_line(from - beside, to - beside, color(control, &"lip"), 1.0, true)
	control.draw_line(from, to, color(control, &"line_strong" if strong else &"line"), 1.5, true)


static func _theme_of(palette: UiPalette) -> Theme:
	if not _themes.has(palette):
		_themes[palette] = ThemeBuilder.build(palette)
	return _themes[palette]


## A shadow behind text on the open picture: dark in the middle, gone at the ends, never a box.
## [param half] reaches from the middle to where nothing is left; [param solid] is the share of it
## that is fully dark.
static func draw_soft_plate(
	control: Control, middle: Vector2, half: Vector2, dark := 0.42, solid := 0.4
) -> void:
	var stops: PackedVector2Array = [
		Vector2(0.0, 1.0),
		Vector2(solid, 1.0),
		Vector2(lerpf(solid, 1.0, 0.3), 0.72),
		Vector2(lerpf(solid, 1.0, 0.65), 0.22),
		Vector2(1.0, 0.0),
	]
	for side: float in [-1.0, 1.0]:
		for index in stops.size() - 1:
			var near := middle.x + side * half.x * stops[index].x
			var far := middle.x + side * half.x * stops[index + 1].x
			var near_tint := Color(0.0, 0.0, 0.0, dark * stops[index].y)
			var far_tint := Color(0.0, 0.0, 0.0, dark * stops[index + 1].y)
			(
				control
				. draw_polygon(
					[
						Vector2(near, middle.y - half.y),
						Vector2(far, middle.y - half.y),
						Vector2(far, middle.y + half.y),
						Vector2(near, middle.y + half.y),
					],
					[near_tint, far_tint, far_tint, near_tint]
				)
			)
