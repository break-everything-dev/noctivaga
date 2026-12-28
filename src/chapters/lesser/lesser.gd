extends StoryChapter
## Chapter 5: the dark pyramid, and who is waiting behind it.
##
## Alone through a dead city (gate, stair, school, her room, the hall where something sleeps), then
## ten seconds of light, a run, and the reason for all of it.

const _OUTSIDE := preload("res://data/world/moods/dead_city.tres")
const _INSIDE := preload("res://data/world/moods/dead_city_inside.tres")
const _TRUE_WORD := preload("res://data/tuning/word/true.tres")
## The outer wall runs along this z.
const _WALL := -92.0
## Seconds the light lasts once he may run.
const _LIGHT_LASTS := 13.0

@export var sky: NightSky
@export var monument: Node3D
## Everything that lights when the current wakes.
@export var windows: Array[MeshInstance3D] = []
@export var sleeper: Sleeper
@export var conduit: Conduit
@export var west_door: Node3D
## What was not kneeling.
@export var hound: HoundPack
@export var naani: Naani
@export var stone: RaisedStone

var _is_inside := false
var _lit := 0.0
var _lights: Tween


func begin(checkpoint: StringName) -> void:
	_light_windows(0.0)
	_hide_her()
	super(checkpoint)
	voices[&"naani"] = naani
	sleeper.woke.connect(_on_sleeper_woke)
	sleeper.stirred.connect(func(_warning: int) -> void: player.murmurs.enabled = false)
	conduit.woken.connect(_wake_the_city)
	hound.broken.connect(_on_hound_gone)
	for name: StringName in [&"Shape", &"Gate"]:
		(get_node("Triggers/%s" % name) as StoryTrigger).fired.connect(_on_way_in.bind(name))
	(get_node(^"Triggers/GoodNight") as StoryTrigger).fired.connect(_say_good_night)


func _checkpoint(id: StringName) -> void:
	player.murmurs.idle_set = &"idle_lesser"
	Audio.music(&"dead_city")
	Audio.ambience(&"dead_city")
	_step_inside(player.global_position.z < _WALL, 0.0)
	match id:
		&"start", &"":
			aim_for(&"objective.find_pyramid")
		&"gate":
			aim_for(&"objective.enter_lesser")
		&"out":
			_open_west_door(0.0)
			sleeper.is_listening = false
			_run_to_her()
		&"her_fire":
			_open_west_door(0.0)
			sleeper.is_listening = false
			hound.queue_free()
			_find_her.call_deferred()
		_:
			aim_for(&"objective.wake_current")


func _process(_delta: float) -> void:
	if player == null:
		return
	var inside := player.global_position.z < _WALL
	if inside != _is_inside:
		_step_inside(inside, 2.5)


# --- The way in ---


func _on_way_in(place: StringName) -> void:
	aim_for(&"objective.find_pyramid" if place == &"Shape" else &"objective.enter_lesser")


func _step_inside(inside: bool, seconds: float) -> void:
	_is_inside = inside
	sky.blend_to(_INSIDE if inside else _OUTSIDE, seconds)


## It is over before he knows that it began: the dark comes down like a hand.
func _on_sleeper_woke() -> void:
	sleeper.wake_up()
	await pause_for(0.8)
	Game.destroyed(&"sleeper")


# --- The current ---


func _wake_the_city() -> void:
	sleeper.is_listening = false
	Audio.sfx(&"current_wakes", conduit)
	Speech.caption(&"caption.current_wakes", conduit)
	Audio.music(&"windows", 1.0)
	var seq := sequence()
	await seq.shot(_shot(^"Conduit"), 1.7, 0.5)
	_light_up(1.0, 5.0)
	seq.shot(_shot(^"Outside"), 0.0)
	glide(_shot(^"Outside"), _shot(^"OutsideFar"), 15.0)
	await seq.wait(3.4)
	await seq.say(&"ch5_110")
	await seq.wait(1.6)
	_open_west_door(2.2)
	seq.shot(_shot(^"Door"), 0.0)
	glide(_shot(^"Door"), _shot(^"DoorOut"), 6.0)
	await seq.wait(2.4)
	seq.shot(_shot(^"Her"), 0.0)
	await seq.say(&"ch5_120")
	player.place_at(($Marks/Door as Node3D).global_transform)
	_heard[&"conduit"] = true
	await seq.finish()
	($Points/Out as Checkpoint).reach()
	_run_to_her()


## The light runs out behind him, and what slept does not sleep any more.
func _run_to_her() -> void:
	aim_for(&"objective.reach_her")
	Audio.music(&"run_to_her", 0.5)
	_light_windows(1.0)
	_wake_hound()
	await pause_for(1.2)
	sleeper.wake_up()
	await pause_for(_LIGHT_LASTS - 5.0)
	Audio.sfx(&"current_dies", conduit)
	Speech.caption(&"caption.current_dies", conduit)
	_light_up(0.0, 4.0)


func _wake_hound() -> void:
	for beast in hound.hounds:
		beast.set_dormant(false)
		beast.senses.alert(player.global_position, 1.0)


func _open_west_door(seconds: float) -> void:
	var open := west_door.position
	open.x = ($Marks/DoorOpen as Node3D).position.x
	if seconds <= 0.0:
		west_door.position = open
		return
	Audio.sfx(&"great_door", west_door)
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(west_door, "position", open, seconds)


func _light_up(amount: float, seconds: float) -> void:
	if _lights != null:
		_lights.kill()
	_lights = create_tween()
	_lights.tween_method(_light_windows, _lit, amount, seconds)


func _light_windows(amount: float) -> void:
	_lit = amount
	for window in windows:
		var glass := window.material_override as ShaderMaterial
		glass.set_shader_parameter(&"lit", amount)
	if monument != null and &"lit" in monument:
		monument.set(&"lit", amount)


# --- Her ---


## Until he has found her she is only a voice in the aether.
func _hide_her() -> void:
	naani.remove_from_group(Bond.COMPANION_GROUP)
	naani.set_following(false)
	naani.ears.process_mode = PROCESS_MODE_DISABLED
	naani.life.process_mode = PROCESS_MODE_DISABLED
	naani.aid.process_mode = PROCESS_MODE_DISABLED
	naani.presence.rhythm = _TRUE_WORD
	naani.presence.answers = true
	naani.presence.answer_delay = 2.8
	naani.be_safe_for(INF)
	naani.play_animation(&"cower")
	for beast in hound.hounds:
		beast.set_dormant(true)


func _on_hound_gone() -> void:
	await pause_for(1.5)
	while player.global_position.distance_to(naani.global_position) > 13.0:
		await pause_for(0.2)
	($Points/HerFire as Checkpoint).reach()
	_find_her()


func _find_her() -> void:
	player.murmurs.enabled = false
	Audio.music(&"", 3.0)
	naani.presence.answers = false
	aim_for(&"objective.answer_her")
	var seq := sequence()
	naani.place_at(($Marks/HerStand as Node3D).global_transform)
	naani.play_animation(&"idle")
	stone.raised = 1.0
	player.diskos.spin(false)
	seq.walk(player, $Marks/HisStand as Node3D, 1.7)
	seq.shot(_shot(^"BehindHer"), 0.0)
	await seq.wait(2.2)
	await seq.say(&"ch5_130", naani)
	seq.shot(_shot(^"HerFace"), 0.0)
	await seq.say(&"ch5_140", player)
	await seq.say(&"ch5_150", naani)
	seq.shot(_shot(^"Across"), 0.0)
	glide(_shot(^"Across"), _shot(^"AcrossNear"), 16.0)
	await seq.say(&"ch5_160", player)
	await seq.say(&"ch5_170", naani)
	seq.shot(_shot(^"HerFace"), 0.0)
	await seq.say(&"ch5_180", naani)
	_heard[&"found"] = true
	await seq.finish()
	await _answer_her()


## The one thing that nobody else could do. He does it with the player's own hand, while her arm
## sinks a little with every breath.
func _answer_her() -> void:
	player.head_look(naani)
	Events.word_entry_finished.connect(_on_word_tried)
	var tiring := create_tween()
	tiring.tween_property(stone, "weariness", 0.7, 14.0)
	await player.hearing.request_word()
	Events.word_entry_finished.disconnect(_on_word_tried)
	tiring.kill()
	set_flag(&"word_failed", false)
	await pause_for(1.4)
	_be_recognised()


func _on_word_tried(success: bool) -> void:
	if success:
		return
	set_flag(&"word_failed")
	stone.weariness = minf(stone.weariness + 0.16, 1.0)
	if not Speech.is_speaking():
		tell(&"answer_wrong")


func _be_recognised() -> void:
	var seq := sequence()
	seq.shot(_shot(^"HerFace"), 0.0)
	await seq.wait(0.8)
	if not seq.skipped:
		await stone.knock(_TRUE_WORD)
	await seq.wait(1.6)
	create_tween().tween_property(stone, "weariness", 1.0, 2.0)
	await seq.say(&"ch5_200", naani)
	stone.raised = 0.0
	seq.shot(_shot(^"HisFace"), 0.0)
	await seq.say(&"ch5_210", player)
	seq.shot(_shot(^"Across"), 0.0)
	seq.walk(naani, $Marks/HerNear as Node3D, 1.1)
	await seq.say(&"ch5_220", naani)
	await seq.say(&"ch5_230", naani)
	_heard[&"answer_right"] = true
	Events.beat_started.emit(chapter_id, &"answer_right")
	seq.shot(_shot(^"Close"), 0.0)
	glide(_shot(^"Close"), _shot(^"Closer"), 34.0)
	Audio.music(&"recognition", 4.0)
	await seq.tell(&"name")
	_heard[&"name"] = true
	seq.play(naani, &"embrace")
	seq.shot(_shot(^"AcrossFar"), 5.0)
	await seq.wait(5.0)
	naani.release()
	await seq.finish()
	await _get_ready()


func _get_ready() -> void:
	naani.add_to_group(Bond.COMPANION_GROUP)
	naani.set_following(true)
	naani.ears.process_mode = PROCESS_MODE_INHERIT
	set_flag(&"together")
	aim_for(&"objective.go_home")
	Audio.ambience(&"dead_city")
	await tell_once(&"ready")


# --- Good night ---


func _say_good_night() -> void:
	player.murmurs.enabled = false
	Audio.music(&"", 4.0)
	var seq := sequence()
	naani.set_following(false)
	seq.shot(_shot(^"TurnBack"), 0.0, 1.5)
	seq.walk(player, $Marks/HisLast as Node3D, 1.5)
	await seq.walk(naani, $Marks/HerLast as Node3D, 1.7)
	await seq.wait(1.2)
	seq.shot(_shot(^"Everybody"), 0.0)
	glide(_shot(^"Everybody"), _shot(^"EverybodyFar"), 30.0)
	await seq.wait(2.6)
	await seq.say(&"ch5_360", naani)
	await seq.wait(1.4)
	seq.shot(_shot(^"HerLastFace"), 0.0)
	await seq.say(&"ch5_370", naani)
	seq.shot(_shot(^"EverybodyFar"), 0.0)
	await seq.wait(1.8)
	await seq.say(&"ch5_380", player)
	await seq.wait(3.4)
	_heard[&"good_night"] = true
	Events.beat_started.emit(chapter_id, &"good_night")
	Events.beat_finished.emit(chapter_id, &"good_night")
	Game.prepare_next()
	await seq.veil(true, 2.5)
	seq.finish()
	finish()


func _shot(camera: NodePath) -> Camera3D:
	return $Shots.get_node(camera) as Camera3D
