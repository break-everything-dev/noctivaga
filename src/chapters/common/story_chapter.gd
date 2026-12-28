class_name StoryChapter
extends Chapter
## A chapter that is told while it is walked. Adds to [Chapter] what every part of the journey
## needs: beats in single file, nothing told twice, and short names for hints and goals.
##
## Whatever has been heard stays heard through a retry, even if it was heard after the checkpoint.
## It is forgotten when the chapter is begun anew.

const _TOLD := "told_"

## What has been told since the chapter was begun, across the fresh copies that retries load.
static var _heard: Dictionary[StringName, bool] = {}
static var _is_retry := false

## The land of this chapter, or null indoors.
var region: Region

var _next_turn := 0
var _turn := 0


func _ready() -> void:
	Events.player_destroyed.connect(func(_cause: StringName) -> void: _is_retry = true)


func begin(checkpoint: StringName) -> void:
	if not _is_retry:
		_heard.clear()
	_is_retry = false
	var regions := find_children("*", "Region", true, false)
	region = regions[0] as Region if not regions.is_empty() else null
	super(checkpoint)


## One beat at a time: a second one waits until the first is over.
func tell(beat: StringName) -> void:
	var mine := _next_turn
	_next_turn += 1
	while _turn < mine:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	await super(beat)
	_turn += 1


## Tells a beat unless it has been told before.
func tell_once(beat: StringName) -> void:
	if not has_told(beat):
		mark_told(beat)
		await tell(beat)


func has_told(beat: StringName) -> bool:
	return _heard.has(beat) or has_flag(StringName(_TOLD + beat))


func mark_told(beat: StringName) -> void:
	_heard[beat] = true
	set_flag(StringName(_TOLD + beat))


## Shows a hint, once. An empty id takes the present one away.
func teach(hint: StringName) -> void:
	if hint == &"":
		Events.tutorial_shown.emit(&"")
	elif not has_told(hint):
		mark_told(hint)
		Events.tutorial_shown.emit(hint)


## Names what the player is after now.
func aim_for(objective: StringName) -> void:
	Events.objective_changed.emit(objective)


## A marker of the region's layout, by id.
func place(id: StringName) -> Marker3D:
	var marker := region.marker(id) if region != null else null
	if marker == null:
		push_error("%s: no marker called %s" % [chapter_id, id])
	return marker


## Waits in game time and returns early if the chapter is gone.
func pause_for(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout
