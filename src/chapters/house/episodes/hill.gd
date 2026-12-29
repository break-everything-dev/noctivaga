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
const _TALKS_WITHIN := 5.5
## So near that sound goes even if he has not spoken to anybody, and how long it waits else.
const _ALONE_AT := 50.0
const _ALONE_AFTER := 60.0
const _WAKES_WITHIN := 5.0
const _BESIDE := 1.7
const _MURMUR_WITHIN := 7.0
const _HUSHED := 0.55
## Seconds between the end of the thought that saves him and the moment the voice gives up.
const _SONG := 9.0

@export var foot: StoryArea
## Where its chimneys first stand over the edge of the hill.
@export var first_sight: StoryArea
@export var chimneys: Node3D
@export var door: Area3D
@export var pull: HousePull
@export var corin: Sleepwalker
@export var others: Array[Sleepwalker] = []
@export var voice: Node3D
@export var beyond: StoryArea
@export var way_home: Path3D
## Steps of the [AutoPath] that go along with Corin, so that the guide leads to him.
@export var beside_him: Array[AutoPoint] = []

var _step := 0
var _house: HouseOfSilence
var _is_song_over := false
var _is_settled := false
var _is_beating := false
var _is_talking := false
var _is_losing := false
var _alone_for := 0.0
var _murmured: Dictionary[Sleepwalker, bool] = {}


func _prepare() -> void:
	_house = chapter.region.get_node(^"SetPieces/house_of_silence") as HouseOfSilence
	pull.is_awake = false
	foot.reached.connect(_on_foot_reached)
	first_sight.reached.connect(_on_first_sight)
	beyond.reached.connect(_on_beyond_reached)
	door.body_entered.connect(_on_door_entered)
	corin.went_in.connect(_on_corin_went_in)
	chapter.voices[&"youth"] = corin
	chapter.voices[&"false_voice"] = voice


func _exit_tree() -> void:
	Audio.hush(0.0, 0.5)


## He stops there for a moment, and so does everything else.
func _on_first_sight() -> void:
	chapter.behold(chimneys.global_position, 3.4, 1.5)


func _on_foot_reached() -> void:
	pull.is_awake = true
	chapter.voices[&"false_voice"] = voice
	chapter.player.murmurs.enabled = false
	chapter.player.tension.enabled = false
	Audio.intensity(1.0)
	chapter.play(&"house", 6.0)
	for walker: Sleepwalker in [corin] + others:
		walker.is_walking = true
	await chapter.tell_once(&"hill")
	chapter.aim_for(&"objective.past_house")


func _process(delta: float) -> void:
	if _house == null:
		return  # the chapter has not begun yet
	_house.regard = move_toward(_house.regard, pull.hold if pull.is_awake else 0.0, delta * 0.3)


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_awake or not chapter.has_told(&"hill") or _is_settled:
		return
	var player := chapter.player
	_hear_murmurs(player)
	var is_beside_him := corin.global_position.distance_to(player.global_position) < _TALKS_WITHIN
	if is_beside_him and _step == 0 and not chapter.has_told(&"trance"):
		_talk()
	for point in beside_him:
		point.global_position = corin.global_position - corin.global_basis.x * _BESIDE
	var distance := voice.global_position.distance_to(player.global_position)
	_alone_for += delta
	var may_begin := chapter.has_told(&"trance") or _alone_for > _ALONE_AFTER
	if not _is_talking and (_step > 0 or may_begin or distance < _ALONE_AT):
		_take_sound_away(distance)
	if _is_song_over and _is_corin_near() and player.is_listening() and not _is_beating:
		_beat_the_word()


## They walk side by side while they speak. The House can wait that long.
func _talk() -> void:
	_is_talking = true
	await chapter.tell_once(&"trance")
	_is_talking = false


# --- Silence ---


func _take_sound_away(distance: float) -> void:
	if _is_losing:
		return
	if _step == 0 and distance < _WIND_GOES:
		_lose(&"caption.no_wind", &"ch3_180")
		Audio.ambience(&"", 3.0)
	elif _step == 1 and distance < _STEPS_GO:
		_lose(&"caption.no_steps", &"ch3_190")
		Audio.hush(1.0, 2.0)
	elif _step == 2 and distance < _VOICE_GOES:
		_step = 3
		_lose_the_voice()


## One thing at a time, with room to notice that it is missing.
func _lose(caption_id: StringName, line_id: StringName) -> void:
	_is_losing = true
	_step += 1
	# The music loses one voice with every sound the world loses.
	Audio.intensity(1.0 - _step / 3.0)
	Speech.caption(caption_id)
	await chapter.say_once(line_id)
	_is_losing = false


func _lose_the_voice() -> void:
	await chapter.say_once(&"ch3_200")
	chapter.play(&"", 0.3)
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
	Audio.hush(_HUSHED, 1.5)
	await chapter.tell_rest(&"wake_youth")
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
			Speech.bark_next(&"youths_murmur", walker)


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
