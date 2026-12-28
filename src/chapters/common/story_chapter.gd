class_name StoryChapter
extends Chapter
## A chapter that tells its story along the way. Adds to [Chapter] what every stretch of the
## journey needs: moments that are told once, safe waiting, and the ground under it.

## Moments heard since this chapter was begun. They outlive a retry, so nothing is said twice.
static var _heard: Dictionary[StringName, bool] = {}
static var _is_retry := false

@export var region: Region


func begin(checkpoint: StringName) -> void:
	if not _is_retry:
		_heard.clear()
	_is_retry = false
	Events.player_destroyed.connect(_on_player_destroyed)
	for trigger: StoryTrigger in find_children("*", "StoryTrigger", true, false):
		trigger.chapter = self
	for rest: FireRest in find_children("*", "FireRest", true, false):
		rest.chapter = self
	for thing: CloseLook in find_children("*", "CloseLook", true, false):
		thing.chapter = self
	super(checkpoint)


## Speaks a moment of the script unless it has been heard, and remembers that it was: the flag
## [code]told_<beat>[/code] is set when it is over.
func tell_once(beat: StringName) -> void:
	if not was_heard(beat):
		_heard[beat] = true
		await tell(beat)
	set_flag(told(beat))


## The same inside a cutscene. A skipped scene counts as heard.
func tell_in(seq: Sequence, beat: StringName) -> void:
	if not seq.skipped:
		await tell_once(beat)
	_heard[beat] = true
	set_flag(told(beat))


## Speaks single lines, each only once.
func say_once(lines: Array[StringName]) -> void:
	for id in lines:
		if was_heard(id):
			continue
		_heard[id] = true
		var line := Speech.find_line(id)
		if line.has("prompt"):
			Events.hint_requested.emit(StringName(line["prompt"] as String))
		await Speech.say(id, voices.get(StringName(line["speaker"] as String)))


func was_heard(beat: StringName) -> bool:
	return _heard.has(beat)


## The flag that says that a moment is over.
static func told(beat: StringName) -> StringName:
	return StringName("told_%s" % beat)


## Waits in game time. Unlike a timer of the tree it ends quietly with the chapter.
func pause_for(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_interval(maxf(seconds, 0.001))
	await tween.finished


## Returns when nothing hunts him any more.
func until_quiet() -> void:
	while player.hunters.is_any():
		await pause_for(0.25)


## Returns when a flag is set.
func until_flag(flag: StringName) -> void:
	while not has_flag(flag):
		await pause_for(0.1)


## Shows what to do next.
func aim_for(objective: StringName) -> void:
	Events.objective_changed.emit(objective)


## Moves something, usually a camera of a scene, to a marker while the scene goes on.
func glide(what: Node3D, to: Node3D, seconds: float) -> Tween:
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var from := what.global_transform
	var target := to.global_transform
	tween.tween_method(
		func(weight: float) -> void: what.global_transform = from.interpolate_with(target, weight),
		0.0,
		1.0,
		seconds
	)
	return tween


## Counts as a retry only when the Wanderer was destroyed, not when somebody comes back later.
func _on_player_destroyed(_cause: StringName) -> void:
	_is_retry = true
