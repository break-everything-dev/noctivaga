class_name Hud
extends Control
## Everything that may appear over the game while it is being played. By default that is almost
## nothing: each part shows itself when an event asks for it and leaves again.
##
## The layout is in hud.tscn. Every part listens to [Events] on its own; this script only settles
## who gives way to whom.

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


func _process(_delta: float) -> void:
	# The dial of the Word stands where the prompt does.
	interact.self_modulate.a = 1.0
	interact.visible = interact.visible and not word_row.visible
