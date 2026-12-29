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

## The music that belongs to this stretch, see [method play].
var _cue: StringName = &""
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


## Overrides call [code]super(id)[/code] first.
func _checkpoint(id: StringName) -> void:
	var order := checkpoint_ids()
	for node in find_children("*", "Episode", true, false):
		var episode := node as Episode
		if episode.over_from != &"" and order.find(episode.over_from) <= order.find(id):
			episode.queue_free()
		else:
			episode.prepare(self)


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


## Speaks one line of a beat that is spread over a scene, unless it has been spoken before.
func say_once(line_id: StringName) -> void:
	if has_told(line_id):
		return
	mark_told(line_id)
	var line := Speech.find_line(line_id)
	if line.has("prompt"):
		Events.hint_requested.emit(StringName(line["prompt"] as String))
	await Speech.say(line_id, voices.get(StringName(line["speaker"] as String)))


## Tells what is left of a beat after some of its lines were spoken with [method say_once].
func tell_rest(beat: StringName) -> void:
	for line in Speech.beat_lines(chapter_id, beat):
		if not line.has("when") or holds(StringName(line["when"] as String)):
			await say_once(line["id"] as StringName)
	close_beat(beat)


## Tells the rest of the game that a beat has been lived through whose lines were spoken one by
## one with [method say_once]. Records depend on it.
func close_beat(beat: StringName) -> void:
	if not has_told(beat):
		mark_told(beat)
		Events.beat_started.emit(chapter_id, beat)
		Events.beat_finished.emit(chapter_id, beat)


func has_told(beat: StringName) -> bool:
	return _heard.has(beat) or has_flag(StringName(_TOLD + beat))


func mark_told(beat: StringName) -> void:
	_heard[beat] = true
	set_flag(StringName(_TOLD + beat))


## Shows a hint, once.
func teach(hint: StringName) -> void:
	if not has_told(hint):
		mark_told(hint)
		Events.hint_requested.emit(hint)


## Lets him stop and look: the picture turns to a point by itself and stays on it for some seconds.
## With [param he_turns] he turns round to it himself. Whoever touches the controls has them back
## at once. Returns true if nobody did.
func behold(point: Vector3, seconds: float, time: float = 2.2, he_turns := false) -> bool:
	player.lock(&"behold", true)
	if he_turns:
		var way := (point - player.global_position) * Vector3(1.0, 0.0, 1.0)
		player.walk_to(player.global_position + way.normalized() * 0.7, 1.1)
	player.camera.show_point(point, seconds + 0.5, time)
	var left := seconds
	while left > 0.0 and player.camera.is_showing() and not _is_hand_on_controls():
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	player.unlock(&"behold")
	return left <= 0.0


func _is_hand_on_controls() -> bool:
	var stick := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	return stick.length() > 0.35 and Input.is_anything_pressed()


## Names what the player is after now.
func aim_for(objective: StringName) -> void:
	Events.objective_changed.emit(objective)


## Music for this stretch of the way. A fire-hole or a short piece may interrupt it; it comes
## back with [method resume_music].
func play(cue: StringName, fade: float = 4.0) -> void:
	_cue = cue
	Audio.music(cue, fade)


func resume_music(fade: float = 5.0) -> void:
	Audio.music(_cue, fade)


## A marker of the region's layout, by id.
func place(id: StringName) -> Marker3D:
	var marker := region.marker(id) if region != null else null
	if marker == null:
		push_error("%s: no marker called %s" % [chapter_id, id])
	return marker


## The sky over this chapter, or null indoors.
func sky() -> NightSky:
	var found := find_children("*", "NightSky", true, false)
	return found[0] as NightSky if not found.is_empty() else null


## A far fire on the horizon in this direction, so that what stands there shows black.
func flare_behind(direction: Vector3, size: float = 1.0) -> void:
	var night := sky()
	if night != null:
		night.flare(atan2(direction.x, -direction.z), size)


## Waits in game time and returns early if the chapter is gone.
func pause_for(seconds: float) -> void:
	await get_tree().create_timer(seconds, false, true).timeout
