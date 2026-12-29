class_name StagedChapter
extends StoryChapter
## A [StoryChapter] with set pieces: cameras that travel, and scenes that wait for the right moment.

## Seconds after which a scene goes on although something is still after him.
const _QUIET_AT_LAST := 45.0


## Waits in game time. Bound to the chapter, so it ends without a word when the chapter goes.
func pause_for(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_interval(maxf(seconds, 0.001))
	await tween.finished


## Returns when nothing hunts him any more.
func until_quiet() -> void:
	# Whatever hunts him from where it cannot reach him must not hold up the story for ever.
	var waited := 0.0
	while waited < _QUIET_AT_LAST and player.hunters.is_any():
		await pause_for(0.25)
		waited += 0.25


## Returns when a flag is set.
func until_flag(flag: StringName) -> void:
	while not has_flag(flag):
		await pause_for(0.1)


## Tells a beat inside a cutscene. In a skipped scene it counts as told.
func tell_in(seq: Sequence, beat: StringName) -> void:
	if not seq.skipped:
		await tell_once(beat)
	close_beat(beat)


## Moves something, usually the camera of a scene, to a marker while the scene goes on.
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


## A camera of this chapter, by name. They stand under a node called Shots.
func shot(camera: String) -> Camera3D:
	return find_child("Shots", true, false).get_node(camera) as Camera3D


## A place of this chapter, by name, under a node called Marks.
func mark(marker: String) -> Node3D:
	return find_child("Marks", true, false).get_node(marker) as Node3D


## Calls [param what] when the Wanderer first comes to a [StoryArea] of this chapter.
func when_at(area: String, what: Callable) -> void:
	(find_child("Areas").get_node(area) as StoryArea).reached.connect(what)


## Returns when the Wanderer is within [param reach] metres of a place, measured along the ground.
func until_near(where: Node3D, reach: float) -> void:
	while player.global_position.distance_to(where.global_position) > reach:
		await pause_for(0.1)
