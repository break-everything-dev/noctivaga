extends StagedChapter
## Chapter 5: the dark pyramid, and who is waiting behind it.
##
## Alone through a dead city (gate, stair, school, her room, the hall where something sleeps), then
## ten seconds of light, a run, and the reason for all of it.

const _OUTSIDE := preload("res://data/world/moods/dead_city.tres")
const _INSIDE := preload("res://data/world/moods/dead_city_inside.tres")
const _TRUE_WORD := preload("res://data/tuning/word/true.tres")
## The outer wall runs along this z.
const _WALL := -92.0
## Metres from her at which the hound has to choose between them.
const _HE_IS_SEEN := 24.0
## Seconds the light lasts once he may run.
const _LIGHT_LASTS := 13.0
## Metres from her fire within which the city may stay away.
const _BY_HER_FIRE := 26.0
## How strongly a fire-hole lights the air, see fire_hole.tscn.
const _FIRE_GLOW := 0.55

@export var monument: LesserRedoubt
## Everything that lights when the current wakes.
@export var windows: Array[MeshInstance3D] = []
@export var sleeper: Sleeper
@export var conduit: Conduit
@export var west_door: Node3D
## What was not kneeling.
@export var hound: HoundPack
## How the hound goes round her while nobody has come.
@export var prowl: CreatureErrand
@export var naani: Naani
@export var stone: HerStone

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
	when_at("Stair", Audio.intensity.bind(0.5))
	when_at("Sleeper", _look_down_on_it)
	when_at("GoodNight", _say_good_night)


func _checkpoint(id: StringName) -> void:
	player.murmurs.idle_set = &"idle_lesser"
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


# --- What sleeps there ---


## The gallery gives one clear look along the whole of it, breathing in its own light.
func _look_down_on_it() -> void:
	Audio.intensity(1.0)
	if has_told(&"sleeper"):
		return
	var seq := sequence()
	seq.shot(shot("Asleep"), 0.0)
	glide(shot("Asleep"), shot("AsleepNear"), 9.0)
	await seq.wait(1.8)
	await tell_in(seq, &"sleeper")
	await seq.wait(1.6)
	await seq.finish()


# --- The way in ---


func _step_inside(inside: bool, seconds: float) -> void:
	_is_inside = inside
	sky().blend_to(_INSIDE if inside else _OUTSIDE, seconds)
	Audio.ambience(&"lesser" if inside else &"dunes")
	if not conduit.is_awake and not has_flag(&"together"):
		Audio.music(&"lesser" if inside else &"")


## It is over before he knows that it began: the dark comes down like a hand.
func _on_sleeper_woke() -> void:
	sleeper.wake_up()
	await pause_for(0.8)
	Game.destroyed(&"sleeper")


# --- The current ---


func _wake_the_city() -> void:
	sleeper.is_listening = false
	Audio.sfx(&"conduit_wakes", conduit)
	Audio.music(&"windows", 0.2)
	var seq := sequence()
	await seq.shot(shot("Conduit"), 1.7, 0.5)
	_light_up(1.0, 5.0)
	seq.shot(shot("Outside"), 0.0)
	glide(shot("Outside"), shot("OutsideFar"), 15.0)
	await seq.wait(3.4)
	await seq.say(&"ch5_110")
	await seq.wait(1.6)
	_open_west_door(2.2)
	seq.shot(shot("Door"), 0.0)
	glide(shot("Door"), shot("DoorOut"), 6.0)
	await seq.wait(2.4)
	seq.shot(shot("Her"), 0.0)
	await seq.say(&"ch5_120")
	player.place_at(mark("Door").global_transform)
	close_beat(&"conduit")
	await seq.finish()
	($Points/Out as Checkpoint).reach()
	_run_to_her()


## The light runs out behind him, and what slept does not sleep any more.
func _run_to_her() -> void:
	aim_for(&"objective.reach_her")
	_light_windows(1.0)
	_wake_hound()
	await pause_for(1.2)
	sleeper.wake_up()
	await pause_for(_LIGHT_LASTS - 5.0)
	Audio.sfx(&"conduit_dies", player)
	_light_up(0.0, 4.0)


## It is not after him. It goes round her fire, closer each time, until he is between them.
func _wake_hound() -> void:
	player.murmurs.enabled = false
	for beast in hound.hounds:
		beast.set_dormant(false)
	prowl.creature = hound.hounds[0]
	prowl.set_out()
	while player.global_position.distance_to(naani.global_position) > _HE_IS_SEEN:
		await pause_for(0.15)
	if not is_instance_valid(hound):
		return
	prowl.stop()
	Audio.sfx(&"hound_menace", hound.hounds[0])
	naani.play_animation(&"startle")
	for beast in hound.hounds:
		beast.senses.alert(player.global_position, 1.0)


func _open_west_door(seconds: float) -> void:
	var open := west_door.position
	open.x = mark("DoorOpen").position.x
	if seconds <= 0.0:
		west_door.position = open
		return
	Audio.sfx(&"door_metal", west_door)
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
	Audio.music(&"found", 3.0)
	naani.presence.answers = false
	aim_for(&"objective.answer_her")
	_show_city(false)
	var seq := sequence()
	naani.place_at(mark("HerStand").global_transform)
	naani.play_animation(&"idle")
	stone.raised = 1.0
	player.diskos.spin(false)
	player.arm(false)
	seq.walk(player, mark("HisStand"), 1.7)
	_let_the_air_glow(false)
	seq.shot(shot("BehindHer"), 0.0)
	await seq.wait(2.2)
	await seq.say(&"ch5_130", naani)
	_let_the_air_glow(true)
	seq.shot(shot("HerFace"), 0.0)
	await seq.say(&"ch5_140", player)
	await seq.say(&"ch5_150", naani)
	seq.shot(shot("Across"), 0.0)
	glide(shot("Across"), shot("AcrossNear"), 16.0)
	await seq.say(&"ch5_160", player)
	await seq.say(&"ch5_170", naani)
	seq.shot(shot("HerFace"), 0.0)
	await seq.say(&"ch5_180", naani)
	close_beat(&"found")
	await seq.finish()
	await _answer_her()


## The one thing that nobody else could do. He does it with the player's own hand, while her arm
## sinks a little with every breath.
func _answer_her() -> void:
	player.head_look(naani)
	Events.word_entry_finished.connect(_on_word_tried)
	var tiring := create_tween()
	tiring.tween_property(stone, "weariness", 0.7, 14.0)
	# It is her face that he says it to, and there that it is seen arriving.
	shot("HerFace").make_current()
	await player.hearing.request_word()
	Events.word_entry_finished.disconnect(_on_word_tried)
	tiring.kill()
	set_flag(&"word_failed", false)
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
	# What he has just said is still on its way: it is seen arriving.
	seq.shot(shot("HerFaceNear"), 0.0)
	await seq.wait(2.4)
	if not seq.skipped:
		await stone.knock(_TRUE_WORD)
	await seq.wait(1.6)
	create_tween().tween_property(stone, "weariness", 1.0, 2.0)
	await seq.say(&"ch5_200", naani)
	stone.raised = 0.0
	Audio.intensity(0.5)
	seq.shot(shot("HisFace"), 0.0)
	await seq.say(&"ch5_210", player)
	seq.shot(shot("Across"), 0.0)
	seq.walk(naani, mark("HerNear"), 1.1)
	await seq.say(&"ch5_220", naani)
	await seq.say(&"ch5_230", naani)
	close_beat(&"answer_right")
	seq.shot(shot("Close"), 0.0)
	glide(shot("Close"), shot("Closer"), 34.0)
	await _remember_the_gate(seq)
	seq.play(naani, &"embrace")
	seq.shot(shot("AcrossFar"), 5.0)
	await seq.wait(5.0)
	naani.release()
	await seq.finish()
	_give_back_the_city()
	await _get_ready()


## The glow of her fire hangs in the air before the long wall of the city and makes a flat orange
## sheet of it. While these two find each other only the dark pyramid stands behind them.
func _show_city(on: bool) -> void:
	for part: Node3D in [$City, west_door, sleeper, $Lights, $Conduit, $Things]:
		part.visible = on


## The same glow, seen from behind her, paints the far hill flat and orange. For that one picture
## her fire lights the ground and the two of them, but not the air.
func _let_the_air_glow(on: bool) -> void:
	for light in $Region/Fires/her_fire.find_children("*", "Light3D", true, false):
		(light as Light3D).light_volumetric_fog_energy = _FIRE_GLOW if on else 0.0


## It must not be seen to come back: he has to look the other way, or walk off.
func _give_back_the_city() -> void:
	var fire := naani.global_position
	while player.global_position.distance_to(fire) < _BY_HER_FIRE:
		if player.camera.forward().z > 0.5:
			break
		await pause_for(0.1)
	_show_city(true)


## The heart of the music comes in with the gate, so its lines are spoken one by one.
func _remember_the_gate(seq: Sequence) -> void:
	for line in Speech.beat_lines(chapter_id, &"name"):
		var id := line["id"] as StringName
		if id == &"ch5_280":
			Audio.intensity(1.0)
		await seq.say(id, voices.get(StringName(line["speaker"] as String)))
	close_beat(&"name")


func _get_ready() -> void:
	naani.add_to_group(Bond.COMPANION_GROUP)
	naani.set_following(true)
	naani.ears.process_mode = PROCESS_MODE_INHERIT
	player.arm(true)
	set_flag(&"together")
	Game.prepare_next()
	aim_for(&"objective.go_home")
	await tell_once(&"ready")


# --- Good night ---


func _say_good_night() -> void:
	player.murmurs.enabled = false
	Audio.music(&"", 6.0)
	var seq := sequence()
	naani.set_following(false)
	seq.shot(shot("TurnBack"), 0.0, 1.5)
	seq.walk(player, mark("HisLast"), 1.5)
	await seq.walk(naani, mark("HerLast"), 1.7)
	await seq.wait(1.2)
	seq.shot(shot("Everybody"), 0.0)
	glide(shot("Everybody"), shot("EverybodyFar"), 30.0)
	await seq.wait(2.6)
	await seq.say(&"ch5_360", naani)
	await seq.wait(1.4)
	seq.shot(shot("HerLastFace"), 0.0)
	await seq.say(&"ch5_370", naani)
	seq.shot(shot("EverybodyFar"), 0.0)
	await seq.wait(1.8)
	await seq.say(&"ch5_380", player)
	Audio.music(&"good_night", 0.3)
	await seq.wait(6.5)
	close_beat(&"good_night")
	await seq.veil(true, 2.5)
	await seq.finish(true)
	finish()
