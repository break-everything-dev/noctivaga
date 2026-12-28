class_name ThemeBuilder
extends RefCounted
## Turns a [UiPalette] into an engine [Theme], so that Night and Vellum can never drift apart.

const _SCROLL_WIDTH := 14.0


static func build(palette: UiPalette) -> Theme:
	var theme := Theme.new()
	theme.default_font = Look.TEXT
	theme.default_font_size = Look.BODY
	var colors := palette.colors()
	for id in colors:
		theme.set_color(id, Look.PALETTE, colors[id])
	# Themes hold whole numbers only.
	theme.set_constant(&"glow", Look.PALETTE, roundi(palette.glow * 100.0))
	theme.set_constant(&"metal", Look.PALETTE, roundi(palette.metal * 100.0))
	theme.set_color(&"font_color", &"Label", palette.text)
	theme.set_constant(&"line_spacing", &"Label", 6)
	_label(theme, &"Quiet", Look.TEXT, Look.SMALL, palette.text_quiet, 5)
	_label(theme, &"Strong", Look.TEXT_STRONG, Look.BODY, palette.text, 5)
	_label(theme, &"Heading", Look.DISPLAY, Look.HEADING, palette.text, 0)
	_label(theme, &"Name", Look.DISPLAY, Look.ITEM, palette.text, 2)
	_label(theme, &"Reading", Look.DISPLAY, Look.READING, palette.text, 13)
	_label(theme, &"ShelfName", Look.TEXT_STRONG, Look.SMALL, palette.text_quiet, 2)
	# Stands beside the plumb line, over the titles that belong to it.
	var shelf := StyleBoxEmpty.new()
	shelf.content_margin_left = MenuItem.INDENT
	shelf.content_margin_top = 16.0
	shelf.content_margin_bottom = 4.0
	theme.set_stylebox(&"normal", &"ShelfName", shelf)
	_scroll_bars(theme, palette)
	return theme


static func _label(
	theme: Theme, id: StringName, font: Font, size: int, color: Color, spacing: int
) -> void:
	theme.set_type_variation(id, &"Label")
	theme.set_font(&"font", id, font)
	theme.set_font_size(&"font_size", id, size)
	theme.set_color(&"font_color", id, color)
	theme.set_constant(&"line_spacing", id, spacing)


## A scale with a mark on it, wide enough to take hold of with a mouse.
static func _scroll_bars(theme: Theme, palette: UiPalette) -> void:
	var track := StyleBoxLine.new()
	track.vertical = true
	track.thickness = 1
	track.color = palette.line
	track.content_margin_left = _SCROLL_WIDTH / 2.0
	track.content_margin_right = _SCROLL_WIDTH / 2.0
	theme.set_stylebox(&"scroll", &"VScrollBar", track)
	theme.set_stylebox(&"scroll_focus", &"VScrollBar", track)
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		var mark := StyleBoxFlat.new()
		mark.bg_color = palette.line_strong if state == &"grabber" else palette.text
		# Drawn thinner than the area that can be grabbed.
		mark.expand_margin_left = -4.0
		mark.expand_margin_right = -4.0
		theme.set_stylebox(state, &"VScrollBar", mark)
	theme.set_stylebox(&"panel", &"ScrollContainer", StyleBoxEmpty.new())
	theme.set_stylebox(&"focus", &"ScrollContainer", StyleBoxEmpty.new())
