extends StagedChapter
## Chapter 6: the House country again, from the other side, together.
##
## The north half of the land of chapter 3, walked south. She hears farther than he does and says
## so; there are two fires, a joke, and a wish. Then the way goes under the House, and she stops in
## the middle of a word.

const _HIDDEN_FOR := 4.0
## Metres from the House at which its silence begins, and at which nothing is left but voices.
const _QUIET := Vector2(150.0, 74.0)
const _MOST_QUIET := 0.72
## Under the House she takes his hand again by herself while he is near. Left behind for this long
## she begins to forget him.
const _TAKES_IT_AGAIN := 1.2
const _NEAR := 3.0
const _FORGETS_AFTER := 6.0
const _TRANCE_SPEED := 0.85
const _BETWEEN_CALLS := 21.0

## Metres at which the walker is about to go by.
const _GOES_BY_AT := 14.0

@export var naani: Naani
@export var stone: HerStone
@export var house: HouseOfSilence
@export var pull: HousePull
## Two of them, breathing. One has a cough.
@export var two_of_them: HumptBand
@export var walker: SilentOne
@export var walker_errand: CreatureErrand
@export var first_fire: FireRest
@export var second_fire: FireRest
## Where she lies; the autopilot and the eye find her by it.
@export var fallen: Interactable
## Falls on her from the House when she has fallen.
@export var house_light: SpotLight3D

var _is_under_the_house := false
var _alone_for := 0.0
var _has_fallen := false


func begin(checkpoint: StringName) -> void:
	fallen.enabled = false
	pull.is_awake = false
	walker.set_dormant(true)
	super(checkpoint)
	voices[&"naani"] = naani
	voices[&"false_voice"] = pull
	when_at("Hears", _hear_two_of_them)
	when_at("StoneBack", _fetch_the_stone)
	when_at("FountainTalk", Audio.intensity.bind(0.5))
	when_at("Fingers", _hide_together)
	when_at("UnderTheHouse", _go_under_the_house)
	when_at("Nearly", _stop_mid_sentence)
	when_at("End", _leave)
	first_fire.rested.connect(func(_is_first: bool) -> void: _keep_her_awake())
	second_fire.rested.connect(_talk_of_the_sun)
	fallen.used.connect(func(_by: Node3D) -> void: _lift_her())


func _checkpoint(id: StringName) -> void:
	super(id)
	player.murmurs.idle_set = &"idle_homeward"
	var at_his_side := player.global_transform.translated_local(Vector3(-0.8, 0.0, 0.2))
	naani.place_at(at_his_side)
	aim_for(&"objective.go_home")
	Audio.ambience(&"dunes")
	if id == &"fallen":
		_be_fallen()
		return
	Audio.music(&"homeward")
	Audio.intensity(0.0)
	player.take_hand.call_deferred(naani)
	if id in [&"start", &""]:
		# She hears them long before she would say so; the script says it better.
		naani.ears.process_mode = PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	if player == null or _has_fallen:
		return
	if _is_under_the_house:
		_be_silent()
		_hold_on(delta)


# --- Two of them, breathing ---


func _hear_two_of_them() -> void:
	Audio.intensity(1.0)
	_crouch_down(_HIDDEN_FOR)
	await tell_once(&"hears")
	if two_of_them.is_hunting():
		set_flag(&"stone_told")
		naani.ears.process_mode = PROCESS_MODE_INHERIT
		return
	var there := mark("StoneFalls").global_position
	naani.play_animation(&"throw")
	await pause_for(0.45)
	await _throw_her_stone(there)
	for man in two_of_them.men:
		man.senses.alert(there, 0.6)
	await tell_once(&"stone")
	set_flag(&"stone_told")
	naani.release()
	naani.ears.process_mode = PROCESS_MODE_INHERIT
	player.take_hand(naani)


## Her stone flies in a high arc, and everybody hears where it lands.
func _throw_her_stone(there: Vector3) -> void:
	stone.let_go()
	var from := stone.global_position
	var peak := 5.0
	var flight := create_tween()
	flight.tween_method(
		func(t: float) -> void:
			stone.global_position = from.lerp(there, t) + Vector3.UP * peak * 4.0 * t * (1.0 - t),
		0.0,
		1.0,
		1.5
	)
	await flight.finished
	Audio.sfx(&"stone_rock", there)
	Events.noise_made.emit(there, 26.0, stone)
	set_flag(&"stone_thrown")


## She wants it back, and goes and gets it.
func _fetch_the_stone() -> void:
	if not has_flag(&"stone_thrown"):
		return
	player.drop_hand()
	await naani.walk_to(stone.global_position, 3.2)
	Audio.sfx(&"stone_pick_up", naani)
	stone.take_up()
	set_flag(&"stone_thrown", false)
	await pause_for(0.4)
	naani.release()


# --- The fires ---


func _keep_her_awake() -> void:
	Audio.music(&"rest", 3.0)
	Audio.intensity(1.0)
	await _until_he_stands()
	Audio.music(&"homeward", 3.0)
	Audio.intensity(0.0)


func _until_he_stands() -> void:
	await pause_for(2.0)
	while player.states.is_in(&"Rest"):
		await pause_for(0.3)


## What the sun was like, who walked on the left, and the answer that he is saving for home.
func _talk_of_the_sun(is_first: bool) -> void:
	Audio.music(&"rest", 3.0)
	Audio.intensity(1.0)
	if is_first:
		await pause_for(4.5)
		if not has_told(&"sun"):
			await _by_the_fire()
	await _until_he_stands()
	Audio.music(&"homeward", 4.0)
	Audio.intensity(0.0)


func _by_the_fire() -> void:
	var seq := sequence()
	seq.shot(shot("FireWide"), 0.0, 2.2)
	glide(shot("FireWide"), shot("FireNear"), 30.0)
	await tell_in(seq, &"sun")
	seq.shot(shot("HerSide"), 0.0)
	glide(shot("HerSide"), shot("HerSideNear"), 14.0)
	await seq.say(&"ch6_330", naani)
	await seq.say(&"ch6_340", player)
	await seq.say(&"ch6_350", naani)
	seq.shot(shot("HisSide"), 0.0)
	await seq.say(&"ch6_360", player)
	close_beat(&"on_the_left")
	seq.shot(shot("FireDark"), 0.0)
	glide(shot("FireDark"), shot("FireDarkFar"), 18.0)
	await tell_in(seq, &"question")
	await seq.wait(1.5)
	await seq.finish()


# --- Little fingers ---


func _hide_together() -> void:
	walker.set_dormant(false)
	walker_errand.set_out()
	# Not before the joke is over. It is a good joke.
	while Speech.is_speaking():
		await pause_for(0.1)
	Audio.intensity(1.0)
	_crouch_down(9.0)
	await say_once(&"ch6_210")
	await say_once(&"ch6_220")
	# It has somewhere to be. So have they.
	if await _it_comes_close():
		await _watch_it_pass()
	await until_quiet()
	walker.senses.forget()
	Audio.intensity(0.5)
	Speech.bark(&"naani_told_you", naani)
	await pause_for(1.8)
	await _wish()


## True when it is about to go by, false if it has seen them or lost its way.
func _it_comes_close() -> bool:
	var waited := 0.0
	while waited < 60.0 and not walker.is_hunting():
		if walker.distance_to(player.global_position) < _GOES_BY_AT:
			return true
		await pause_for(0.2)
		waited += 0.2
	return false


## Two faces low in the moss, and something grey that goes past them without a sound.
func _watch_it_pass() -> void:
	if naani.global_position.distance_to(player.global_position) > 4.0:
		return
	player.bond.pulls_down = true
	var seq := sequence()
	var middle := player.global_position.lerp(naani.global_position, 0.5)
	var ahead := middle.direction_to(walker.global_position) * Vector3(1.0, 0.0, 1.0)
	# It goes the way that its errand goes; the eye stands behind it and looks along.
	var along := Vector3.RIGHT
	var view := shot("Moss")
	var eye := middle - along * 1.9 + ahead.normalized() * 0.55
	eye.y = maxf(region.height_at(eye) + 0.35, middle.y + 0.62)
	view.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(
		middle + along * 3.4 + ahead.normalized() * 2.6 + Vector3.UP * 0.75, Vector3.UP
	)
	seq.shot(view, 0.0, 0.7)
	var nearest := INF
	var waited := 0.0
	while waited < 16.0 and not seq.skipped and not walker.is_hunting():
		var distance := walker.distance_to(player.global_position)
		nearest = minf(nearest, distance)
		if distance > nearest + 7.0:
			break
		await seq.wait(0.1)
		waited += 0.1
	await seq.finish()
	player.bond.pulls_down = false


func _wish() -> void:
	if naani.global_position.distance_to(player.global_position) > 6.0:
		close_beat(&"little_fingers")
		return
	var seq := sequence()
	var side := player.global_transform.translated_local(Vector3(-0.62, 0.0, -0.1))
	naani.place_at(side.rotated_local(Vector3.UP, -1.2))
	var hands := shot("Fingers")
	hands.global_transform = _look_from(Vector3(-0.35, 1.25, -1.25), Vector3(-0.3, 1.0, -0.05))
	seq.shot(hands, 0.0, 0.8)
	seq.play(naani, &"pinky")
	await seq.wait(0.5)
	await seq.say(&"ch6_230", naani)
	await seq.say(&"ch6_240", player)
	var faces := shot("Faces")
	faces.global_transform = _look_from(Vector3(1.5, 1.6, -1.5), Vector3(-0.3, 1.5, -0.05))
	seq.shot(faces, 0.0)
	await seq.say(&"ch6_250", naani)
	close_beat(&"little_fingers")
	naani.release()
	await seq.finish()
	player.take_hand(naani)
	Audio.intensity(0.0)


# --- Under the House ---


func _go_under_the_house() -> void:
	_is_under_the_house = true
	pull.is_awake = true
	player.murmurs.enabled = false
	naani.life.process_mode = PROCESS_MODE_DISABLED
	aim_for(&"objective.past_house_again")
	Audio.ambience(&"house_country", 4.0)
	Audio.music(&"house", 5.0)
	Audio.intensity(0.4)
	await tell_once(&"under_the_house")
	while _is_under_the_house:
		await pause_for(_BETWEEN_CALLS)
		if _is_under_the_house:
			Speech.bark(&"false_voice_calls", pull)


## Sound leaves the land by nearness, not by time.
func _be_silent() -> void:
	var near := smoothstep(_QUIET.x, _QUIET.y, _to_the_house())
	Audio.hush(near * _MOST_QUIET, 0.4)
	house.regard = near


func _to_the_house() -> float:
	return player.global_position.distance_to(pull.global_position)


## Hand in hand they are two. Alone, she begins to go where it is lit.
func _hold_on(delta: float) -> void:
	if player.bond.companion == naani:
		_alone_for = 0.0
		return
	_alone_for += delta
	var distance := naani.global_position.distance_to(player.global_position)
	if _alone_for >= _TAKES_IT_AGAIN and distance < _NEAR:
		naani.set_following(true)
		player.take_hand(naani)
		return
	if _alone_for >= _FORGETS_AFTER and naani.follows:
		naani.set_following(false)
		naani.walk_to(pull.global_position, _TRANCE_SPEED)
	if not naani.follows and naani.global_position.distance_to(pull.global_position) < 9.0:
		_is_under_the_house = false
		Game.destroyed(&"house")


# --- In the middle of a word ---


func _stop_mid_sentence() -> void:
	_is_under_the_house = false
	naani.set_following(true)
	naani.release()
	# The sentence is said to him, not after him.
	while naani.global_position.distance_to(player.global_position) > _NEAR:
		await pause_for(0.2)
	player.take_hand(naani)
	Audio.hush(0.35, 2.0)
	if not has_told(&"ch6_450"):
		mark_told(&"ch6_450")
		await Speech.say(&"ch6_450", naani)
	await _walk_on_without_her()
	await _find_her_lying()
	close_beat(&"mid_sentence")


## The hand tells it first. It slides out of his, her steps stop, and he walks on three paces,
## smiling, before anybody looks round.
func _walk_on_without_her() -> void:
	var from := player.global_transform
	_silence()
	naani.collapse()
	player.drop_hand()
	var seq := sequence(true, false)
	var on := mark("WalksOn")
	on.global_transform = from.translated_local(Vector3(0.1, 0.0, -5.4))
	# The eye stands between the place where she stopped and the place where he will notice.
	var view := shot("LooksBack")
	var eye := from * Vector3(2.5, 0.0, -1.0)
	eye.y = maxf(region.height_at(eye), player.global_position.y) + 1.9
	var there := on.global_position
	there.y = region.height_at(there) + 1.15
	view.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(there, Vector3.UP)
	var back := view.global_transform.looking_at(from * Vector3(-0.7, 0.2, 0.3), Vector3.UP)
	seq.shot(view, 0.0, 1.1)
	seq.walk(player, on, 1.25)
	await seq.wait(1.5)
	await seq.say(&"ch6_460", player)
	await seq.wait(0.9)
	# And now the eye turns back by itself.
	_shine_on_her()
	var turn := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var start := view.global_basis.get_rotation_quaternion()
	var end := back.basis.get_rotation_quaternion()
	turn.tween_method(
		func(weight: float) -> void: view.global_basis = Basis(start.slerp(end, weight)),
		0.0,
		1.0,
		2.6
	)
	await seq.wait(4.4)
	await seq.finish()


## He is on his knees beside her. Nothing is asked of him; she is lifted when he can.
func _find_her_lying() -> void:
	var seq := sequence(true, false)
	var beside := _beside_her()
	player.place_at(beside)
	seq.play(player, &"kneel_idle")
	var view := shot("Kneels")
	var here := beside * Vector3(2.3, 0.55, 0.4)
	view.global_transform = Transform3D(Basis.IDENTITY, here).looking_at(
		beside * Vector3(0.0, 0.62, -0.45), Vector3.UP
	)
	seq.shot(view, 0.0)
	await seq.wait(1.2)
	await seq.say(&"ch6_470", player)
	await seq.wait(1.2)
	await seq.say(&"ch6_480", player)
	await seq.wait(1.0)
	await seq.say(&"ch6_490")
	await seq.finish()
	_find_her_fallen()


## A step from her, facing her.
func _beside_her() -> Transform3D:
	var her := naani.global_position
	var away := ((player.global_position - her) * Vector3(1.0, 0.0, 1.0)).normalized()
	if away.length() < 0.5:
		away = Vector3.RIGHT
	var spot := her + away * 0.75
	spot.y = region.height_at(spot) + 0.05
	return Transform3D(Basis.looking_at(-away, Vector3.UP), spot)


## The House has seen what it wanted to see, and goes on looking for a while.
func _shine_on_her() -> void:
	var her := naani.global_position
	var from := her.direction_to(pull.global_position) * Vector3(1.0, 0.0, 1.0)
	house_light.global_position = her + from.normalized() * 15.0 + Vector3.UP * 6.5
	house_light.look_at(her + Vector3.UP * 0.2)
	create_tween().tween_property(house_light, "light_energy", 7.0, 2.2)


## Everything stops with her, in the same frame.
func _silence() -> void:
	_has_fallen = true
	pull.is_awake = false
	house.regard = 1.0
	Audio.music(&"", 0.0)
	Audio.ambience(&"", 0.0)
	Audio.hush(1.0, 0.01)
	var gone := create_tween()
	gone.tween_property(sky(), "darkness", 0.55, 0.25)
	create_tween().tween_property(house, "regard", 0.0, 6.0)


func _find_her_fallen() -> void:
	fallen.global_position = naani.global_position + Vector3.UP * 0.5
	fallen.enabled = true
	Game.prepare_next()
	(find_child("AutoPath") as AutoPath).get_node(^"HerSide").set(
		&"global_position", naani.global_position
	)
	set_flag(&"found_fallen")
	checkpoint_here(&"fallen")


## A retry from here begins beside her.
func checkpoint_here(id: StringName) -> void:
	for node in find_children("*", "Checkpoint", true, false):
		if (node as Checkpoint).id == id:
			(node as Checkpoint).reach()


func _be_fallen() -> void:
	for beat: StringName in [&"mid_sentence", &"ch6_450", &"ch6_460", &"ch6_470", &"ch6_480"]:
		mark_told(beat)
	_silence()
	naani.collapse()
	await pause_for(0.2)
	_shine_on_her()
	player.place_at(_beside_her())
	player.play_animation(&"kneel_idle")
	_find_her_fallen()


## There is a heartbeat, a long way off.
func _lift_her() -> void:
	fallen.enabled = false
	player.head_look(null)
	player.lock(&"lifting", true)
	player.play_animation(&"kneel")
	await pause_for(1.5)
	Audio.loop(&"heart_far", naani)
	Audio.hush(0.0, 9.0)
	player.carry(naani)
	player.unlock(&"lifting")
	set_flag(&"lifted")
	aim_for(&"objective.carry_her")
	await tell_once(&"lifted")
	set_flag(&"on_the_way")


func _leave() -> void:
	await until_flag(&"on_the_way")
	player.lock(&"leaving")
	Game.veil.cover(2.5)
	await pause_for(2.8)
	finish()


# --- Helpers ---


## She goes down and takes him with her.
func _crouch_down(seconds: float) -> void:
	player.bond.pulls_down = true
	await pause_for(seconds)
	player.bond.pulls_down = false


## A camera at a place beside him, in his own directions, looking at another.
func _look_from(eye: Vector3, at: Vector3) -> Transform3D:
	var here := player.global_transform
	return Transform3D(Basis.IDENTITY, here * eye).looking_at(here * at, Vector3.UP)
