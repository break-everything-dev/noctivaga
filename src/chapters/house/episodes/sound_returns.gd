extends Episode
## Down the far side of the hill the world gives everything back, one sound at a time, in the
## order in which nobody would think to miss it. Then, from the north, the true Word.

const _BREATH_AT := 106.0
const _BOOTS_AT := 122.0
const _HER_AT := 142.0

@export var house: Node3D
@export var naani: AetherSource
@export var exit: StoryArea

var _step := 0


func _prepare() -> void:
	exit.reached.connect(func() -> void: chapter.finish())
	if chapter.has_told(&"sound_returns"):
		_step = 3


func _physics_process(delta: float) -> void:
	super(delta)
	if chapter == null or _step >= 3 or not chapter.has_flag(&"left_house"):
		return
	var distance := house.global_position.distance_to(chapter.player.global_position)
	if _step == 0 and distance > _BREATH_AT:
		_step = 1
		Audio.hush(0.6, 3.0)
		Speech.caption(&"caption.breath_back")
		chapter.say_once(&"ch3_350")
	elif _step == 1 and distance > _BOOTS_AT:
		_step = 2
		Audio.hush(0.0, 5.0)
		Audio.ambience(&"house_country", 5.0)
		Speech.caption(&"caption.wind")
		chapter.say_once(&"ch3_360")
	elif _step == 2 and distance > _HER_AT:
		_step = 3
		naani.send_call()
		Speech.caption(&"caption.word_true", naani)
		await chapter.pause_for(2.4)
		await chapter.say_once(&"ch3_370")
		chapter.close_beat(&"sound_returns")
		chapter.player.murmurs.enabled = true
		chapter.player.tension.enabled = true
		chapter.play(&"circle", 10.0)
		chapter.aim_for(&"objective.follow_word")
		Game.prepare_next()
