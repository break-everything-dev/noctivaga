class_name Hud
extends Control
## Everything that may appear over the game while it is being played. By default that is almost
## nothing: each part shows itself when an event asks for it and leaves again.
##
## The layout is in hud.tscn. Every part listens to [Events] on its own; this script only settles
## who gives way to whom.

## Where the subtitles end, as a share of the height (interface.tscn).
const WORDS_END := 0.89

## Below this width notices stand under the hints instead of beside them.
const _NARROW := 1500.0

@onready var interact: InteractPrompt = %InteractPrompt
@onready var tutorial: TutorialPrompt = %TutorialPrompt
@onready var objective: ObjectiveLine = %ObjectiveLine
@onready var word_row: WordRow = %WordRow
@onready var notices: Notices = %Notices


func _ready() -> void:
	theme = Look.night()
	Events.title_entered.connect(hide)
	Events.chapter_started.connect(func(_id: StringName) -> void: show())
	hide()
	resized.connect(_arrange)
	Settings.changed.connect(_on_setting_changed)
	_arrange()


func _process(_delta: float) -> void:
	# The dial of the Word stands where the prompt does.
	interact.gives_way = word_row.visible


## Prompts keep clear of the subtitles, however large those are.
func _arrange() -> void:
	var words_begin := size.y * WORDS_END - Subtitles.most_room()
	_centre_at(interact, minf(size.y * 0.71, words_begin - 40.0))
	_centre_at(word_row, minf(size.y * 0.68, words_begin - 106.0))
	var top := 0.11 if size.x >= _NARROW else 0.3
	notices.anchor_top = top
	notices.anchor_bottom = top


func _centre_at(part: Control, y: float) -> void:
	part.anchor_top = y / maxf(size.y, 1.0)
	part.anchor_bottom = part.anchor_top


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key in [&"interface.subtitle_size", &"interface.speaker_names"]:
		_arrange()
