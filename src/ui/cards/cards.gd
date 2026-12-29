class_name Cards
extends Control
## Everything shown between two pieces of play: the card of a chapter, loading, being destroyed.

## After this many failures at one place the game mentions, once, that it can be made kinder.
const _FAILURES_BEFORE_HINT := 3
const _ASSIST_HINT := &"destroyed.assist_hint"

var _was_destroyed := false
var _failures := 0

@onready var chapter: ChapterCard = %ChapterCard
@onready var death: DeathCard = %DeathCard
@onready var loading: LoadingCard = %LoadingCard


func _ready() -> void:
	theme = Look.night()
	Events.chapter_loading.connect(_on_chapter_loading)
	Events.chapter_started.connect(_on_chapter_started)
	Events.player_destroyed.connect(_on_player_destroyed)
	Events.checkpoint_reached.connect(func(_id: StringName) -> void: _failures = 0)
	Events.title_entered.connect(_on_title_entered)
	chapter.finished.connect(Game.release_curtain)


func _on_chapter_loading(id: StringName, checkpoint: StringName) -> void:
	if _was_destroyed or Game.is_retrying:
		return
	var is_known := not TextCatalogue.find(StringName("chapter.%s.title" % id)).is_empty()
	if checkpoint == &"" and is_known and not CommandLine.current().is_automated():
		Game.hold_curtain()
		chapter.begin(id)
	else:
		loading.begin()


func _on_chapter_started(_id: StringName) -> void:
	_leave_all()
	if _was_destroyed and _failures == _FAILURES_BEFORE_HINT:
		Events.hint_requested.emit(_ASSIST_HINT)
	_was_destroyed = false


func _on_title_entered() -> void:
	_leave_all()
	_was_destroyed = false


func _on_player_destroyed(cause: StringName) -> void:
	_was_destroyed = true
	_failures += 1
	death.begin(cause)


func _leave_all() -> void:
	for card: FadingControl in [chapter, death, loading]:
		card.leave()
