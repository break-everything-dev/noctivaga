class_name LastRoadValley
extends Node3D
## The Country of Silence. She lies on the Road, the Millions sing, he walks on the left.
##
## Told in one breath: nothing here can fail, and nothing hurries him until the one thing that does.

## Metres from where she lies to the place where the living have to stop.
const _TO_THE_EDGE := 146.0
const _WALKING := 1.35
## The Road is quicker inside the light.
const _GOING := 2.0
## The silence after the good night. One whole Word would be enough; this is longer.
const _SILENCE := 6.5
const _STONE_FALLS := 2.1
## She waits for him when he is farther behind than this.
const _WAITS_BEYOND := 11.0
## The first of the Millions stand this far from the middle of the Road.
const _CROWD := 6.9
const _FENCE_STEP := 6.0

@export var bier: Bier
@export var master: Extra
@export var faithful: Array[Extra] = []
@export var head_spot: Interactable
@export var rings: KnockRings
@export var country: Node3D
## Keeps the living out of the light until it is time.
@export var edge: CollisionShape3D

var _chapter: StagedChapter
## They walk where they belong while the Road moves.
var _in_place := false

@onready var _millions := country.get_node(^"Millions") as Multitude
@onready var _road := country.get_node(^"Road") as RoadStrip


func play(chapter: StagedChapter, checkpoint: StringName) -> void:
	_chapter = chapter
	_fence()
	_take_places(false)
	head_spot.enabled = false
	chapter.voices[&"monstruwacan"] = master
	chapter.voices[&"naani"] = bier.naani
	Audio.music(&"", 2.0)
	Audio.ambience(&"last_road")
	chapter.player.allow(&"sprint", false)
	chapter.aim_for(&"objective.walk_beside")
	if checkpoint == &"vapour":
		bier.advance(_TO_THE_EDGE)
		_take_places(true)
		await _say_good_night()
		return
	await _arrive()
	await _see_her()
	await _take_the_place()
	await _walk_beside_her()
	await _say_good_night()


func _physics_process(_delta: float) -> void:
	_road.speed = bier.speed
	if _in_place:
		_keep_places()
		_wait_for_him()


# --- Before the Road moves ---


func _arrive() -> void:
	if _chapter.has_told(&"valley"):
		return
	var seq := _chapter.sequence()
	seq.shot(_chapter.shot("High"), 0.0)
	_chapter.glide(_chapter.shot("High"), _chapter.shot("Low"), 13.0)
	await seq.wait(3.0)
	await _chapter.tell_in(seq, &"valley")
	await seq.wait(2.2)
	await seq.finish()


func _see_her() -> void:
	await _chapter.until_near(bier, 6.5)
	var seq := _chapter.sequence()
	seq.walk(_chapter.player, bier.get_node(^"HisStand") as Node3D, 1.2)
	seq.shot(_chapter.shot("Robe"), 0.0)
	_chapter.glide(_chapter.shot("Robe"), _chapter.shot("RobeAlong"), 15.0)
	await seq.wait(1.4)
	await seq.say(&"ch8_020", master)
	await seq.say(&"ch8_030", master)
	seq.shot(_chapter.shot("Stitches"), 0.0)
	await seq.say(&"ch8_040")
	seq.shot(_chapter.shot("Hand"), 0.0)
	_chapter.glide(_chapter.shot("Hand"), _chapter.shot("HandNear"), 8.0)
	await seq.say(&"ch8_050", master)
	await seq.wait(1.2)
	_chapter.close_beat(&"robe")
	seq.shot(_chapter.shot("Places"), 0.0)
	await seq.say(&"ch8_060", master)
	await seq.finish()


## The place at the head is kept for Love. He has to take it himself.
func _take_the_place() -> void:
	head_spot.enabled = true
	# He may do it while the Master is still speaking.
	head_spot.used.connect(func(_by: Node3D) -> void: _chapter.set_flag(&"at_her_head"))
	await _chapter.say_once(&"ch8_070")
	_chapter.close_beat(&"places")
	await _chapter.until_flag(&"at_her_head")
	head_spot.enabled = false
	await _chapter.pause_for(0.9)


# --- Walking beside her ---


func _walk_beside_her() -> void:
	Audio.loop(&"road_moves", bier)
	Audio.loop(&"crowd_weep", bier)
	_take_places(true)
	bier.roll(_WALKING, 3.0)
	Audio.music(&"calling_song", 2.0)
	Audio.intensity(0.0)
	var start := bier.global_position
	await _until_travelled(start, 14.0)
	await _chapter.say_once(&"ch8_080")
	await _until_travelled(start, 34.0)
	# It comes over the hills like wind over grass.
	Audio.intensity(0.5)
	_swell(1.0, 9.0)
	await _until_travelled(start, 62.0)
	Audio.intensity(1.0)
	await _chapter.say_once(&"ch8_090")
	_chapter.close_beat(&"road_moves")
	await _until_travelled(start, 92.0)
	_swell(0.25, 14.0)
	Audio.intensity(0.5)
	await _until_travelled(start, _TO_THE_EDGE - 9.0)
	Audio.music(&"", 6.0)
	await _until_travelled(start, _TO_THE_EDGE)


## The living go no farther. She does.
func _say_good_night() -> void:
	var player := _chapter.player
	_take_places(false)
	(_chapter.get_node(^"Points/Vapour") as Checkpoint).reach()
	bier.roll(_GOING, 4.0)
	player.lock(&"edge", true)
	player.head_look(bier)
	await _chapter.say_once(&"ch8_100")
	await _chapter.say_once(&"ch8_110")
	Audio.ambience(&"", 4.0)
	await _chapter.say_once(&"ch8_120")
	_chapter.close_beat(&"good_night")
	await player.hearing.request_word()
	await _hear_nothing()


func _hear_nothing() -> void:
	Audio.hush(1.0, 1.5)
	await _chapter.pause_for(_SILENCE)
	Audio.sfx(&"stone_word_far", bier.naani)
	rings.global_position = bier.global_position + Vector3.UP * 1.4
	await rings.knock()
	await _chapter.pause_for(1.5)
	await _chapter.say_once(&"ch8_130")
	await _chapter.say_once(&"ch8_140")
	_chapter.close_beat(&"knock")
	await _run()


# --- Run ---


func _run() -> void:
	var player := _chapter.player
	Audio.hush(0.0, 0.3)
	Audio.sfx(&"road_stops", bier)
	bier.roll(0.0, 1.6)
	edge.disabled = true
	# The controls come back with the first word, not after it.
	player.allow(&"sprint", true)
	player.unlock(&"edge")
	player.head_look(null)
	_chapter.aim_for(&"objective.run")
	_shout()
	_millions.lamps = 1.0
	_swell(1.0, 2.0)
	_brighten(9.0)
	bier.naani.play_animation(&"wake")
	await _chapter.until_near(bier, 2.6)
	await _still_here()


func _shout() -> void:
	await _chapter.say_once(&"ch8_150")
	Audio.music(&"run", 0.0)
	Audio.sfx(&"crowd_cheer", _chapter.player)
	await _chapter.say_once(&"ch8_160")
	_chapter.close_beat(&"run")


func _still_here() -> void:
	Speech.stop()
	var player := _chapter.player
	var seq := _chapter.sequence()
	Audio.music(&"still_here", 1.5)
	player.place_at((bier.get_node(^"HisKnees") as Node3D).global_transform)
	seq.play(player, &"kneel")
	seq.shot(_chapter.shot("Eyes"), 0.0)
	_chapter.glide(_chapter.shot("Eyes"), _chapter.shot("EyesNear"), 16.0)
	await seq.wait(2.6)
	await seq.say(&"ch8_170", bier.naani)
	await seq.say(&"ch8_180")
	seq.shot(_chapter.shot("Both"), 0.0)
	_chapter.glide(_chapter.shot("Both"), _chapter.shot("BothFar"), 22.0)
	await seq.say(&"ch8_190", bier.naani)
	await seq.say(&"ch8_200", bier.naani)
	_let_the_stone_fall()
	await seq.wait(_STONE_FALLS)
	await seq.say(&"ch8_210", master)
	await seq.wait(1.6)
	_chapter.close_beat(&"still_here")
	await seq.veil(true, 3.5, Color.WHITE)
	await seq.finish(true)
	_chapter.call(&"go_to_the_fields")


## Her hand opens. It has been shut for a chapter and a half.
func _let_the_stone_fall() -> void:
	var from := bier.stone.global_position
	bier.stone.set_process(false)
	var side := bier.global_basis.x
	var over := from + side * 0.24
	var fall := side * 0.16 + Vector3.DOWN * 0.72
	var tween := create_tween()
	tween.tween_property(bier.stone, "global_position", over, 0.35)
	tween.tween_method(
		func(t: float) -> void: bier.stone.global_position = over + fall * Vector3(t, t * t, t),
		0.0,
		1.0,
		0.38
	)
	tween.tween_callback(func() -> void: Audio.sfx(&"stone_knock_light", bier))


# --- Helpers ---


## While the Road moves they walk where they belong; at the edge they stay behind.
func _take_places(on: bool) -> void:
	_in_place = on
	var gait := &"walk" if on else &"idle"
	_keep_places()
	for who: Extra in [master] + faithful:
		who.play_animation(gait)


## Honour at her feet, Faithfulness on either side behind her. The place at the head is not theirs.
func _keep_places() -> void:
	_keep_place(master, Vector3(0.0, 0.0, -3.1))
	for index in faithful.size():
		_keep_place(faithful[index], Vector3(-1.9 + 3.8 * index, 0.0, 2.6))


func _keep_place(who: Extra, offset: Vector3) -> void:
	var spot := bier.global_transform * offset
	spot.y = _chapter.region.height_at(spot)
	who.global_position = spot
	who.rotation.y = bier.rotation.y


## Nothing hurries him here, not even the Road.
func _wait_for_him() -> void:
	var behind := bier.global_transform.affine_inverse() * _chapter.player.global_position
	var pace := 0.0 if behind.z > _WAITS_BEYOND else _WALKING
	if not is_equal_approx(bier.wanted_speed, pace):
		bier.roll(pace, 2.0)


## A low wall that nobody sees, where the people stand: one does not walk through mourners.
func _fence() -> void:
	var body := StaticBody3D.new()
	body.collision_mask = 0
	add_child(body)
	var curve := bier.line.curve
	var along := 0.0
	while along < curve.get_baked_length():
		var here := bier.line.to_global(curve.sample_baked(along, true))
		var ahead := bier.line.to_global(curve.sample_baked(along + 1.0, true))
		var turn := Basis.looking_at((ahead - here).normalized(), Vector3.UP)
		for side: float in [-1.0, 1.0]:
			var post := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.4, 3.0, _FENCE_STEP + 1.0)
			post.shape = box
			post.transform = Transform3D(turn, here + turn.x * side * _CROWD + Vector3.UP)
			body.add_child(post)
		along += _FENCE_STEP


func _until_travelled(from: Vector3, metres: float) -> void:
	while bier.global_position.distance_to(from) < metres:
		await _chapter.pause_for(0.1)


func _swell(to: float, seconds: float) -> void:
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(_millions, "swell", to, seconds)


## The nearer he comes, the less there is but light.
func _brighten(seconds: float) -> void:
	var env := (country.get_node(^"NightSky") as NightSky).environment()
	var glow := env.tonemap_exposure
	create_tween().tween_property(env, "tonemap_exposure", glow * 2.1, seconds)
