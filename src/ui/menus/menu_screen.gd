class_name MenuScreen
extends Control
## Base of every menu screen. A screen builds its content in [method _build], says what is chosen
## first, and asks for other screens by signal; [MenuStack] does the rest.

## Another screen should open on top of this one.
signal screen_requested(screen: MenuScreen)
## This screen is done.
signal closed

## What stands behind the screen: the engraved plate, the darkened game with a plate at its left, or
## whatever is there already.
enum Backdrop { PLATE, GAME, NONE }

var backdrop := Backdrop.PLATE
## An overlay leaves the screen beneath it in sight.
var is_overlay := false
## How plainly the engraving of the plate is seen; less behind a page of reading.
var engraving := 1.0
## How far the ember has come up, for a screen that makes an entrance.
var ember_strength := 1.0
## False while another screen lies on top. Set by [MenuStack].
var is_active := true
var frame: SafeFrame
var column: VBoxContainer
## The row of buttons at the foot.
var foot: HFlowContainer

var _last_focus: Control


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


## Screens that are not made of a column override this without calling it.
func _ready() -> void:
	frame = SafeFrame.new()
	column = VBoxContainer.new()
	foot = HFlowContainer.new()
	add_child(frame)
	frame.add_child(column)
	column.add_theme_constant_override("separation", 18)
	foot.add_theme_constant_override("h_separation", 44)
	_build()
	if foot.get_child_count() > 0:
		column.add_child(foot)


## Fills [member column]. Override.
func _build() -> void:
	pass


## What is chosen when the screen opens. Override.
func first_focus() -> Control:
	return null


## The player wants to leave. Override to refuse or to do something first.
func go_back() -> void:
	closed.emit()


## Called when the screen beneath comes to the front again.
func returned() -> void:
	pass


## Puts the choice back where it was, or where it starts.
func restore_focus() -> void:
	var target := _last_focus
	if target == null or not target.is_visible_in_tree():
		target = first_focus()
	if target != null:
		target.grab_focus()


func remember_focus() -> void:
	var owner_now := get_viewport().gui_get_focus_owner()
	if owner_now != null and is_ancestor_of(owner_now):
		_last_focus = owner_now


func add_heading(text: String) -> Label:
	var heading := Label.new()
	heading.theme_type_variation = &"Heading"
	heading.text = text
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(heading)
	return heading


## A part of the screen that scrolls when it does not fit, and follows the choice.
func add_scroll(content: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(content)
	column.add_child(scroll)
	return scroll


func add_hint(action: StringName, text_id: StringName, deed: Callable) -> HintButton:
	var hint := HintButton.new(action, text_id, deed)
	foot.add_child(hint)
	return hint


## The usual pair at the foot of a screen.
func add_usual_hints() -> void:
	add_hint(&"ui_accept", &"menu.accept", func() -> void: _press_chosen())
	add_hint(&"ui_cancel", &"menu.back", go_back)


## A paragraph that wraps.
static func paragraph(text: String, variation: StringName = &"") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	return label


func _press_chosen() -> void:
	var chosen := get_viewport().gui_get_focus_owner()
	if chosen is BaseButton:
		(chosen as BaseButton).pressed.emit()
	elif chosen != null and chosen.has_method(&"press"):
		chosen.call(&"press")
