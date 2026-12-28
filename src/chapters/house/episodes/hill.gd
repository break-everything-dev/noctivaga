extends Episode
## The hill of the House of Silence.
##
## The young men walk up it. The way north crosses theirs. Step by step sound leaves the world:
## wind, footsteps, breath, voice, until only the false voice is left, and the tune, finished.
## Then there is a short time in which the last of the young men can be reached, by the Word, by
## somebody who is willing to climb nearer to the door than he likes.

## Metres from the door at which things fall silent, and at which they come back.
const _WIND_GOES := 84.0
const _STEPS_GO := 76.0
const _VOICE_GOES := 69.0
const _TALKS_WITHIN := 4.0
const _WAKES_WITHIN := 5.0
const _MURMUR_WITHIN := 7.0
const _HUSHED := 0.55
## Seconds between the end of the thought that saves him and the moment the voice gives up.
const _SONG := 9.0

@export var foot: StoryArea
@export var door: Area3D
@export var pull: HousePull
@export var corin: Sleepwalker
@export var others: Array[Sleepwalker] = []
@export var voice: Node3D
@export var beyond: StoryArea
@export var way_home: Path3D

var _step := 0
var _is_song_over := false
var _is_settled := false
var _is_beating := false
var _murmured: Dictionary[Sleepwalker, bool] = {}


func _prepare() -> void:
	pull.is_awake = false
	foot.reached.connect(_on_foot_reached)
	beyond.reached.connect(_on_beyond_reached)
	door.body_entered.connect(_on_door_entered)
	corin.went_in.connect(_on_corin_went_in)
	chapter.voices[&"youth"] = corin
	chapter.voices[&"false_voice"] = voice


func _exit_tree() -> void:
	Audio.hush(0.0, 0.5)


func _on_foot_reached() -> void:
	pull.is_awake = true
	chapter.voices[&"false_voice"] = voice
	chapter.player.murmurs.enabled = false
	Audio.music(&"house", 6.0)
	for walker: Sleepwalker in [corin] + others:
		walker.is_walking = true
	await chapter.tell_once(&"hill")
	chapter.aim_for(&"objective.past_house")


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_awake or not chapter.has_told(&"hill") or _is_settled:
		return
	var player := chapter.player
	_hear_murmurs(player)
	if not chapter.has_told(&"trance"):
		if corin.global_position.distance_to(player.global_position) < _TALKS_WITHIN:
			chapter.tell_once(&"trance")
	_take_sound_away(voice.global_position.distance_to(player.global_position))
	if _is_song_over and not _is_beating and player.is_listening() and _is_corin_near():
		_beat_the_word()


# --- Silence ---


func _take_sound_away(distance: float) -> void:
	if _step == 0 and distance < _WIND_GOES:
		_step = 1
		Audio.ambience(&"", 3.0)
		Speech.caption(&"caption.no_wind")
		chapter.say_once(&"ch3_180")
	elif _step == 1 and distance < _STEPS_GO:
		_step = 2
		_drown(1.0, 2.0)
		Speech.caption(&"caption.no_steps")
		chapter.say_once(&"ch3_190")
	elif _step == 2 and distance < _VOICE_GOES:
		_step = 3
		_lose_the_voice()


func _lose_the_voice() -> void:
	await chapter.say_once(&"ch3_200")
	Audio.music(&"", 0.3)
	Speech.caption(&"caption.no_voice")
	for line: StringName in [&"ch3_210", &"ch3_220", &"ch3_230", &"ch3_240"]:
		await chapter.say_once(line)
	Audio.music(&"false_song", 0.5)
	Speech.caption(&"caption.hum_false", voice)
	await chapter.pause_for(_SONG)
	await chapter.say_once(&"ch3_250")
	chapter.close_beat(&"sound_leaves")
	_is_song_over = true
	chapter.set_flag(&"song_over")
	if _is_settled:
		return
	chapter.aim_for(&"objective.reach_youth")
	while not _is_corin_near() and not _is_settled:
		await get_tree().physics_frame
	if not _is_settled:
		# His own voice is the first thing he takes back.
		await chapter.say_once(&"ch3_260")


## Mutes the ordinary world for good, whatever else would hush it more gently.
func _drown(amount: float, seconds: float) -> void:
	Audio.hush(amount, seconds)


# --- The young men ---


func _is_corin_near() -> bool:
	var distance := corin.global_position.distance_to(chapter.player.global_position)
	return corin.is_walking and distance < _WAKES_WITHIN


func _beat_the_word() -> void:
	_is_beating = true
	corin.is_walking = false
	await chapter.player.hearing.request_word()
	if _is_settled:
		return
	_is_settled = true
	corin.wake_up()
	(chapter as HouseChapter).decide_youth(true)
	pull.is_awake = false
	_drown(_HUSHED, 1.5)
	await chapter.tell_once(&"wake_youth")
	corin.run_home(_way_down())
	_part()


func _on_corin_went_in() -> void:
	if _is_settled:
		return
	_is_settled = true
	(chapter as HouseChapter).decide_youth(false)
	await chapter.tell_once(&"youth_lost")
	_part()


func _part() -> void:
	chapter.aim_for(&"objective.leave_house")


func _hear_murmurs(player: Player) -> void:
	for walker in others:
		if _murmured.has(walker) or not walker.visible:
			continue
		if walker.global_position.distance_to(player.global_position) < _MURMUR_WITHIN:
			_murmured[walker] = true
			Speech.bark(&"youths_murmur", walker)


func _way_down() -> PackedVector3Array:
	var points := PackedVector3Array()
	for index in way_home.curve.point_count:
		points.append(way_home.to_global(way_home.curve.get_point_position(index)))
	return points


# --- Leaving ---


func _on_door_entered(_body: Node3D) -> void:
	Game.destroyed(&"house")


func _on_beyond_reached() -> void:
	if not _is_settled:
		_is_settled = true
		(chapter as HouseChapter).decide_youth(false)
		await chapter.tell_once(&"youth_lost")
	pull.is_awake = false
	await chapter.tell_once(&"farewell_house")
	chapter.set_flag(&"left_house")
