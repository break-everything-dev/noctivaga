class_name LastRoadValley
extends Node3D
## The Country of Silence. She lies on the Road, the Millions sing, he walks on the left.
##
## Told in one breath: nothing here can fail, and nothing hurries him until the one thing that does.

## Metres from where she lies to the place where the living have to stop.
const _TO_THE_EDGE := 100.0
const _WALKING := 1.35
## The Road is quicker inside the light, and slows when she is as far away as a man can run in
## twelve seconds.
const _GOING := 2.0
const _FAR := 82.0
## How far into her waking her eyes are open and her head still lies.
const _EYES_OPEN := 5.45
## The silence after the good night. One whole Word would be enough; this is longer.
const _SILENCE := 6.5
## Degrees that he bends down to her.
const _BENDS_TO_HER := 9.0
const _STONE_FALLS := 2.1
## She waits for him when he is farther behind than this.
const _WAITS_BEYOND := 11.0
## He belongs beside her head. Within so many metres of her he goes at her pace, a little faster if
## he has fallen behind and slower if he has gone ahead; farther ahead than this he looks round.
const _BESIDE_HER := 3.0
const _HIS_PLACE := 1.1
const _DRAWN_BACK := 0.32
const _LOOKS_ROUND := -1.6
## Half of her bier, in metres.
const _HALF := 1.3
## One goes before him, one beyond her: he can see them both.
const _FAITHFUL: Array[Vector3] = [Vector3(-1.75, 0.0, -2.5), Vector3(1.75, 0.0, -0.7)]
## The first of the Millions stand this far from the middle of the Road.
const _CROWD := 6.9
const _FENCE_STEP := 6.0

@export var bier: Bier
@export var master: Extra
@export var faithful: Array[Extra] = []
@export var head_spot: Interactable
@export var rings: KnockRings
@export var crowd: Parting
@export var roadside: Roadside
@export var country: Node3D
## Keeps the living out of the light until it is time.
@export var edge: CollisionShape3D

var _chapter: StagedChapter
## They walk where they belong while the Road moves.
var _in_place := false
var _is_leaving := false
var _his_heart: AudioStreamPlayer3D
var _his_breath: AudioStreamPlayer3D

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
	roadside.gather(_TO_THE_EDGE, _corin_lives(), _FAR - 6.0)
	if checkpoint == &"vapour":
		roadside.be_quiet()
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
		_keep_him_beside_her()
	if _is_leaving:
		var gone := bier.global_position.distance_to(_chapter.player.global_position)
		bier.roll(_GOING * clampf((_FAR - gone) / 14.0, 0.0, 1.0), 2.0)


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
	var player := _chapter.player
	var seq := _chapter.sequence()
	# Her face and nothing else, for as long as the Master can keep to the facts.
	seq.shot(_chapter.shot("HerFace"), 0.0)
	_chapter.glide(_chapter.shot("HerFace"), _chapter.shot("HerFaceNear"), 18.0)
	await seq.wait(2.6)
	await seq.say(&"ch8_020", master)
	await seq.say(&"ch8_030", master)
	# Then her hand, and his beside it. He does not touch it.
	bier.show_her_hand()
	player.place_at((bier.get_node(^"ByHerHand") as Node3D).global_transform)
	seq.play(player, &"kneel_idle")
	seq.shot(_chapter.shot("HerHand"), 0.0)
	var hand := _lay_his_hand_down()
	await seq.wait(3.2)
	await seq.say(&"ch8_040")
	await seq.say(&"ch8_050", master)
	await seq.wait(2.2)
	_chapter.close_beat(&"robe")
	hand.queue_free()
	bier.cover_her()
	player.place_at((bier.get_node(^"HisKnees") as Node3D).global_transform)
	seq.play(player, &"kneel_idle")
	seq.shot(_chapter.shot("Places"), 0.0)
	# The view comes back to him as this picture leaves it: down the Road, and not into the crowd.
	player.camera.nudge(angle_difference(player.camera.yaw(), bier.global_rotation.y))
	await seq.say(&"ch8_060", master)
	await seq.finish()


## His hand comes into the picture and lies down next to hers.
func _lay_his_hand_down() -> ArmReach:
	var bones := _chapter.player.find_children("*", "Skeleton3D", true, false)
	var hand := ArmReach.attach(bones[0] as Skeleton3D, "r")
	var goal := bier.get_node(^"HisHand") as Node3D
	var rests := goal.position
	goal.position += Vector3(0.24, 0.10, 0.05)
	var tween := hand.create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(goal, "position", rests, 2.4).set_delay(0.7)
	_reach_for(hand, goal)
	return hand


func _reach_for(hand: ArmReach, what: Node3D) -> void:
	while is_instance_valid(hand) and not hand.is_queued_for_deletion():
		hand.reach(what.global_position, Vector3.DOWN)
		await get_tree().process_frame


## The place at the head is kept for Love. He has to take it himself.
func _take_the_place() -> void:
	head_spot.enabled = true
	# He may do it while the Master is still speaking.
	head_spot.used.connect(_stand_at_her_head, CONNECT_ONE_SHOT)
	await _chapter.say_once(&"ch8_070")
	_chapter.close_beat(&"places")
	await _chapter.until_flag(&"at_her_head")
	head_spot.enabled = false
	await _chapter.pause_for(0.9)


## He has taken his place, and does not leave it before the Road moves.
func _stand_at_her_head(_by: Node3D) -> void:
	_chapter.player.keep_pace(0.2)
	_chapter.set_flag(&"at_her_head")


# --- Walking beside her ---


func _walk_beside_her() -> void:
	Audio.loop(&"road_moves", bier)
	Audio.loop(&"crowd_weep", bier)
	_take_places(true)
	bier.roll(_WALKING, 2.0)
	Audio.music(&"calling_song", 2.0)
	Audio.intensity(0.0)
	# The eye is on her side of him and higher, so that her face goes with them.
	_chapter.frame_him(1.0, 2.2, 3.3)
	var start := bier.global_position
	await _until_travelled(start, 7.0)
	await _chapter.say_once(&"ch8_080")
	await _until_travelled(start, 24.0)
	Audio.intensity(0.5)
	_swell(1.0, 9.0)
	await _until_travelled(start, 46.0)
	# It comes over the hills like wind over grass, and can be seen coming.
	Audio.intensity(1.0)
	roadside.lift_the_lights(13.0)
	await _until_travelled(start, 51.0)
	await _chapter.say_once(&"ch8_090")
	_chapter.close_beat(&"road_moves")
	await _until_travelled(start, 68.0)
	_swell(0.25, 12.0)
	Audio.intensity(0.5)
	await _until_travelled(start, _TO_THE_EDGE - 9.0)
	Audio.music(&"", 6.0)
	await _until_travelled(start, _TO_THE_EDGE)


## His pace is hers. Whoever only pushes the stick forward stays with her on her last way.
func _keep_him_beside_her() -> void:
	var player := _chapter.player
	var his := bier.global_transform.affine_inverse() * player.global_position
	var beside := Vector2(his.x, maxf(absf(his.z) - _HALF, 0.0)).length() < _BESIDE_HER
	var share := clampf(1.0 + (his.z - _HIS_PLACE) * _DRAWN_BACK, 0.12, 1.7)
	player.keep_pace(maxf(bier.speed, 0.5) * share if beside or his.z < 0.0 else 0.0)
	player.head_look(bier.naani if his.z < _LOOKS_ROUND else null)


## A journey that does not know is told that he lives (docs/STORY.md, section 4).
func _corin_lives() -> bool:
	var is_lost := SaveGame.recall(&"youth_lost", false) as bool
	return SaveGame.recall(&"youth_saved", not is_lost) as bool


## The living go no farther. She does.
func _say_good_night() -> void:
	var player := _chapter.player
	_take_places(false)
	player.keep_pace(0.0)
	_chapter.frame_him()
	(_chapter.get_node(^"Points/Vapour") as Checkpoint).reach()
	_is_leaving = true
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
	_is_leaving = false
	bier.roll(0.0, 1.6)
	edge.disabled = true
	_open_the_way()
	# The controls come back with the first word, not after it.
	player.allow(&"sprint", true)
	player.unlock(&"edge")
	player.head_look(null)
	_chapter.aim_for(&"objective.run")
	_shout()
	roadside.watch(player)
	roadside.shout(2.2)
	_millions.lamps = 1.0
	_swell(1.0, 2.0)
	_brighten(9.0)
	_his_heart = Audio.loop(&"heart", player)
	_his_breath = Audio.loop(&"breath_hard", player)
	await _run_to_her()
	await _still_here()


## No picture is made for him here and nothing is said. There are his legs, his breath and his
## heart, and people getting out of the way.
func _run_to_her() -> void:
	var player := _chapter.player
	var far := maxf(player.global_position.distance_to(bier.global_position), 1.0)
	while player.global_position.distance_to(bier.global_position) > 2.6:
		var left := clampf(player.global_position.distance_to(bier.global_position) / far, 0.0, 1.0)
		_set_level(_his_heart, lerpf(2.0, -14.0, left))
		_set_level(_his_breath, lerpf(-1.0, -12.0, left))
		# The nearer she is, the less there is of anybody else.
		Audio.hush(0.75 * (1.0 - left), 0.2)
		await _chapter.pause_for(0.1)
	for sound: AudioStreamPlayer3D in [_his_heart, _his_breath]:
		if sound != null:
			sound.queue_free()
	Audio.hush(0.0, 1.0)


func _set_level(sound: AudioStreamPlayer3D, decibels: float) -> void:
	if sound != null:
		sound.volume_db = decibels


func _open_the_way() -> void:
	var curve := bier.line.curve
	var her := curve.get_closest_offset(bier.line.to_local(bier.global_position))
	var his := curve.get_closest_offset(bier.line.to_local(_chapter.player.global_position))
	crowd.player = _chapter.player
	crowd.press_in(his + 5.0, her - 7.0)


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
	roadside.draw_back(2.5)
	player.place_at((bier.get_node(^"HisKnees") as Node3D).global_transform)
	_kneel(seq)
	seq.shot(_chapter.shot("Eyes"), 0.0)
	_chapter.glide(_chapter.shot("Eyes"), _chapter.shot("EyesNear"), 16.0)
	await seq.wait(2.6)
	bier.naani.play_part(&"wake", 4.7, _EYES_OPEN, 0.4)
	await seq.wait(1.6)
	await seq.say(&"ch8_170", bier.naani)
	await seq.say(&"ch8_180")
	player.place_at((bier.get_node(^"CloseToHer") as Node3D).global_transform)
	seq.play(player, &"kneel_idle")
	Stoop.attach(player, _BENDS_TO_HER)
	bier.let_her_sit()
	Feeling.meet(bier.naani, player)
	Feeling.smile(bier.naani, 0.6, 2.5)
	Feeling.worry(player, 0.5, 0.4)
	bier.touch_his_face(player)
	# Not to the end of it: there she would already be getting up.
	bier.naani.play_part(&"wake", 7.45, 7.9, 0.07)
	seq.shot(_chapter.shot("Both"), 0.0)
	_chapter.glide(_chapter.shot("Both"), _chapter.shot("BothFar"), 22.0)
	await seq.say(&"ch8_190", bier.naani)
	await seq.say(&"ch8_200", bier.naani)
	_let_the_stone_fall()
	await seq.wait(_STONE_FALLS)
	await seq.say(&"ch8_210", master)
	await seq.wait(1.6)
	_chapter.close_beat(&"still_here")
	await seq.veil(true, 3.5, LastRoad.evening())
	await seq.finish(true)
	_chapter.call(&"go_to_the_fields")


func _kneel(seq: Sequence) -> void:
	await seq.play(_chapter.player, &"kneel")
	if is_instance_valid(seq) and not seq.skipped:
		seq.play(_chapter.player, &"kneel_idle")


## Her hand opens. It has been shut for a chapter and a half.
func _let_the_stone_fall() -> void:
	var from := bier.stone.global_position
	bier.stone.let_go()
	var side := bier.global_basis.x
	var over := from + side * 0.2
	var fall := side * 0.2 + Vector3.DOWN * 0.86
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


## Honour at her feet, Faithfulness on either side of her. The place at the head is not theirs.
func _keep_places() -> void:
	_keep_place(master, Vector3(0.0, 0.0, -3.1))
	for index in faithful.size():
		_keep_place(faithful[index], _FAITHFUL[index])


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
	create_tween().tween_property(env, "tonemap_exposure", glow * 1.5, seconds)
