extends StagedChapter
## Chapter 7: she lies in his arms, and the whole Land is awake.
##
## The Grey Dunes again, walked home. He cannot run or hide. The Redoubt sees them; its people
## begin to beat the Word, and he walks inside it. To save the two of them the city puts out every
## light it has, even the one in the Tower.

## The Set Speech, as the light in the Tower says it: seconds of light, then of dark.
const _SET_SPEECH: Array[float] = [0.9, 0.35, 0.3, 0.3, 0.3, 0.9, 0.9, 0.35, 0.9, 0.35, 0.3, 1.4]
## The two shoulders of the Land from which hounds come at last.
const _TARGETS: Array[Vector3] = [
	Vector3(2600.0, 60.0, -5200.0), Vector3(-2300.0, 80.0, -2900.0), Vector3(420.0, 40.0, -380.0)
]
const _DARK := 0.97
## Metres ahead of him at which the first of the army comes out of the dark.
const _THEY_START := 62.0

@export var naani: Naani
@export var stone: HerStone
@export var circle: CircleOfLight
@export var ring: ChoirRing
@export var army: Army
@export var warden: Extra
@export var master: Extra
@export var ear: Node3D
## They come from both sides after the Road.
@export var hounds: Array[HoundPack] = []
## What gathers round the ring and cannot come in.
@export var besiegers: Array[HoundPack] = []
@export var lurkers: Array[HumptBand] = []
## The last ones, when the light has gone.
@export var last_pack: HoundPack
@export var gate_light: OmniLight3D
## Those who have been standing at the Circle since the hour they saw him.
@export var people: Node3D

var _redoubt: GreatRedoubt
var _watcher: Watcher
var _is_in_choir := false


func begin(checkpoint: StringName) -> void:
	for packs: Array[HoundPack] in [hounds, besiegers, [last_pack] as Array[HoundPack]]:
		for pack in packs:
			_sleep(pack.hounds, true)
	for band in lurkers:
		_sleep(band.men, true)
	_remember_corin()
	super(checkpoint)
	voices[&"naani"] = naani
	voices[&"gate_warden"] = warden
	voices[&"monstruwacan"] = master
	when_at("Laughter", _hear_the_laughter)
	when_at("Seen", _be_seen)
	when_at("Hounds", _hounds_on_both_sides)
	when_at("FirstVoice", _hear_one_voice)
	when_at("Guns", tell_once.bind(&"guns"))
	when_at("LightsOut", _put_out_the_lights)
	when_at("Told", _be_told)
	circle.crossed.connect(_step_over_the_circle)
	ring.beaten.connect(_on_beat)
	ring.left.connect(_step_out_of_the_choir)
	ring.entered.connect(func() -> void: player.set_dread(0.0))


func _checkpoint(id: StringName) -> void:
	super(id)
	_redoubt = region.get_node(^"SetPieces/great_redoubt") as GreatRedoubt
	_watcher = region.get_node(^"SetPieces/watcher_ne") as Watcher
	army.region = region
	army.player = player
	_lift_her()
	player.murmurs.idle_set = &"carry_talk"
	aim_for(&"objective.carry_her")
	Audio.ambience(&"night_awake")
	Audio.hush(0.0, 0.5)
	match id:
		&"choir", &"gully":
			_watcher.stir = 1.0
			_join_the_choir(id == &"gully")
		&"dark":
			_watcher.stir = 1.0
			if has_told(&"in_the_dark"):
				_wake_after_the_fire()
			else:
				_put_out_the_lights()
		&"road", &"throat":
			_watcher.stir = 1.0
			Audio.music(&"mile_dread")
			Audio.intensity(0.5)
		_:
			Audio.music(&"mile_dread")
			Audio.intensity(0.0)


func _physics_process(_delta: float) -> void:
	if not _is_in_choir:
		return
	# The dark cannot close: while he is inside, no courage helps them.
	if ring.holds(player.global_position):
		for pack in besiegers:
			pack.boldness = 0.0
	# Every beat turns the Humpt Men to stone. They creep in the silence between two Words.
	for band in lurkers:
		band.light_gate = ring.flash * ring.power


## She is in his arms from the first frame. She is not somebody who follows him here.
func _lift_her() -> void:
	naani.remove_from_group(Bond.COMPANION_GROUP)
	naani.ears.process_mode = PROCESS_MODE_DISABLED
	naani.life.process_mode = PROCESS_MODE_DISABLED
	naani.aid.process_mode = PROCESS_MODE_DISABLED
	naani.global_position = player.global_position
	player.carry.call_deferred(naani)


## A journey that does not know is told that he lives (docs/STORY.md, section 4).
func _remember_corin() -> void:
	var is_lost := SaveGame.recall(&"youth_lost", false) as bool
	var is_saved := SaveGame.recall(&"youth_saved", not is_lost) as bool
	set_flag(&"youth_saved", is_saved)
	set_flag(&"youth_lost", not is_saved)


# --- The Land awake ---


func _hear_the_laughter() -> void:
	Audio.sfx(&"great_laughter", player.global_position + Vector3(160.0, 20.0, 40.0))
	await pause_for(3.6)
	await tell_once(&"laughter")
	await pause_for(1.5)
	Audio.sfx(&"watcher_wake", ear)
	Events.camera_shaken.emit(0.4, player.global_position)
	_watcher.stir = 1.0
	player.head_look(ear)
	Audio.intensity(0.5)
	await pause_for(1.6)
	await tell_once(&"ear")
	player.head_look(null)


## A light in the Tower goes on and off. It has never done that.
func _be_seen() -> void:
	_watcher.ear_target = player.global_position
	_flash_the_set_speech()
	await pause_for(2.2)
	Audio.music(&"mile_seen", 2.0)
	await tell_once(&"seen")


func _flash_the_set_speech() -> void:
	var tower := Marker3D.new()
	add_child(tower)
	tower.global_position = _redoubt.global_position + Vector3.UP * GreatRedoubt.HEIGHT * 0.1
	player.head_look(tower)
	for index in _SET_SPEECH.size():
		_redoubt.final_light = 1.0 if index % 2 == 0 else 0.0
		await pause_for(_SET_SPEECH[index])
	_redoubt.final_light = 1.0
	player.head_look(null)
	tower.queue_free()


func _hounds_on_both_sides() -> void:
	Audio.sfx(&"hound_pack", player.global_position + Vector3(-50.0, 2.0, 10.0))
	await pause_for(1.4)
	Audio.music(&"mile_dread", 1.5)
	Audio.intensity(1.0)
	_loose(hounds)
	await tell_once(&"hounds")


# --- The Word ---


## Everything stops to listen to one person at a window.
func _hear_one_voice() -> void:
	Audio.music(&"", 3.0)
	for pack in hounds:
		pack.patience = 4.0
	aim_for(&"objective.stay_in_choir")
	await pause_for(1.5)
	await tell_once(&"first_voice_saved" if holds(&"youth_saved") else &"first_voice_lost")
	ring.gather(player)
	ring.grow(0.35, 3.4, 0.8)
	Audio.sfx(&"one_fist", null)
	for pack in hounds:
		pack.shake(1.0)
	await pause_for(3.6)
	(find_child("Choir") as Checkpoint).reach()
	await _hear_them_all()


func _hear_them_all() -> void:
	_is_in_choir = true
	Audio.music(&"mile_many", 0.0)
	ring.follows_music = true
	Audio.intensity(0.35)
	ring.grow(0.55, 4.4, 2.0)
	await say_once(&"ch7_150")
	Audio.intensity(0.7)
	ring.grow(0.78, 6.0, 2.0)
	await say_once(&"ch7_160")
	Audio.intensity(1.0)
	ring.grow(1.0, 7.6, 2.0)
	await say_once(&"ch7_170")
	_besiege()
	await say_once(&"ch7_180")
	await say_once(&"ch7_200")
	close_beat(&"many_voices")
	_keep_time_with_him()


## After a retry: they have never stopped.
func _join_the_choir(is_late: bool) -> void:
	ring.gather(player)
	ring.power = 1.0
	ring.radius = 7.6
	_is_in_choir = true
	ring.follows_music = true
	Audio.music(&"mile_many", 0.5)
	Audio.intensity(1.0)
	aim_for(&"objective.stay_in_choir")
	_besiege()
	if not is_late and not has_told(&"many_voices"):
		_hear_them_all()
	else:
		_keep_time_with_him()


func _besiege() -> void:
	_loose(besiegers)
	for band in lurkers:
		_sleep(band.men, false)


func _keep_time_with_him() -> void:
	player.murmurs.idle_set = &""
	while _is_in_choir:
		await pause_for(24.0)
		if _is_in_choir:
			Speech.bark(&"millions_keep_time")


func _on_beat(weight: float) -> void:
	_redoubt.pulse(weight * ring.power)
	if ring.power > 0.9:
		Events.camera_shaken.emit(0.05 * weight, player.global_position)


func _step_out_of_the_choir() -> void:
	if _is_in_choir:
		player.set_dread(0.6)


# --- Dark, and fire ---


## Every light there is goes out for them, from the foot to the peak, and then the last one.
func _put_out_the_lights() -> void:
	(find_child("Dark") as Checkpoint).reach()
	player.murmurs.enabled = false
	if not has_told(&"guns"):
		await tell_once(&"guns")
	Audio.sfx(&"guns_wake", null)
	await tell_once(&"lights_out")
	_is_in_choir = false
	Audio.music(&"", 2.0)
	Audio.ambience(&"", 3.0)
	Audio.sfx(&"lights_out", null)
	ring.fall_silent(4.0)
	_drive_off(hounds + besiegers)
	create_tween().tween_property(circle, "power", 0.0, 3.0)
	player.lock(&"dark", true)
	var darkness := _redoubt.go_dark(6.0)
	await darkness.finished
	create_tween().tween_property(sky(), "darkness", _DARK, 2.5)
	await pause_for(0.8)
	create_tween().tween_property(_redoubt, "final_light", 0.0, 1.6)
	await pause_for(1.8)
	for pack in hounds + besiegers:
		_sleep(pack.hounds, true)
	Audio.hush(1.0, 1.5)
	await pause_for(3.0)
	# The question from the gate. Nothing else is heard in the world.
	await say_once(&"ch7_250")
	await say_once(&"ch7_260")
	close_beat(&"in_the_dark")
	await pause_for(1.5)
	await _fire()


## The loudest sound since the world broke open, and a second of day.
func _fire() -> void:
	Audio.hush(0.0, 0.05)
	Audio.sfx(&"guns_fire", null)
	Events.camera_shaken.emit(1.0, player.global_position)
	_redoubt.fire_weapon(0, _TARGETS[0])
	await pause_for(0.9)
	_redoubt.fire_weapon(1, _TARGETS[1])
	Events.camera_shaken.emit(0.8, player.global_position)
	await pause_for(1.1)
	_redoubt.fire_weapon(2, _TARGETS[2])
	Events.camera_shaken.emit(1.0, player.global_position)
	Audio.sfx(&"ears_ringing", null)
	_watcher.stir = 0.0
	await pause_for(1.6)
	create_tween().tween_property(sky(), "darkness", 0.0, 9.0)
	player.unlock(&"dark")
	await tell_once(&"fire")
	await _go_home()


## After a retry: it has all been said and fired already.
func _wake_after_the_fire() -> void:
	player.murmurs.enabled = false
	_redoubt.lit = 0.0
	_redoubt.final_light = 0.0
	circle.power = 0.0
	_go_home()


func _go_home() -> void:
	aim_for(&"objective.reach_circle")
	Audio.ambience(&"night_awake", 4.0)
	Audio.music(&"mile_guns", 1.0)
	Audio.intensity(1.0)
	_loose([last_pack] as Array[HoundPack])
	await _until_near_home()
	await _open_the_gate()


func _until_near_home() -> void:
	var waited := 0.0
	while waited < 26.0 and player.global_position.z < 352.0:
		await pause_for(0.25)
		waited += 0.25


# --- Home ---


func _open_the_gate() -> void:
	Audio.sfx(&"gate_opens", null)
	create_tween().tween_property(gate_light, "light_energy", 14.0, 5.0)
	_redoubt.light_up(30.0)
	create_tween().tween_property(_redoubt, "final_light", 1.0, 4.0)
	await say_once(&"ch7_280")
	Audio.music(&"mile_gate", 1.0)
	Audio.sfx(&"crowd_cheer", null)
	Audio.loop(&"army_march", player)
	var home := army.line.curve.get_closest_offset(army.line.to_local(player.global_position))
	army.set_out(home - _THEY_START)
	people.visible = true
	last_pack.shake(1.0)
	set_flag(&"army")
	Game.prepare_next()
	await pause_for(9.0)
	await say_once(&"ch7_290")
	close_beat(&"army")


## The Circle, starved to feed the guns, is only a line on the ground. He says it all the same.
func _step_over_the_circle(outward: bool) -> void:
	if outward or has_told(&"circle_again"):
		return
	create_tween().tween_property(circle, "power", 1.0, 6.0)
	await tell_once(&"circle_again")


func _be_told() -> void:
	player.murmurs.enabled = false
	Speech.stop()
	Audio.music(&"", 3.0)
	Audio.ambience(&"", 4.0)
	Audio.hush(0.85, 4.0)
	var seq := sequence()
	seq.walk(player, mark("HeStands"), 1.2)
	seq.walk(master, mark("MasterStands"), 1.1)
	seq.shot(shot("Coming"), 0.0, 1.5)
	await seq.wait(4.2)
	player.put_down()
	naani.place_at(mark("SheLies").global_transform)
	naani.play_animation(&"lie")
	player.place_at(mark("HeKneels").global_transform)
	seq.play(player, &"kneel_idle")
	seq.play(master, &"grieve")
	seq.shot(shot("Listening"), 0.0)
	glide(shot("Listening"), shot("ListeningNear"), 26.0)
	await seq.wait(2.4)
	await seq.say(&"ch7_310", master)
	await seq.wait(4.5)
	await seq.say(&"ch7_320", master)
	await seq.wait(1.6)
	seq.shot(shot("HisFace"), 0.0)
	await seq.say(&"ch7_330", player)
	close_beat(&"told")
	await seq.wait(2.5)
	await seq.veil(true, 3.0)
	await seq.finish(true)
	finish()


# --- Helpers ---


func _loose(packs: Array[HoundPack]) -> void:
	for pack in packs:
		_sleep(pack.hounds, false)
		for hound in pack.hounds:
			hound.senses.alert(player.global_position, 1.0)


## Beasts that have known one light all their lives do not stay when it goes out. Nobody is bitten
## while he can do nothing.
func _drive_off(packs: Array[HoundPack]) -> void:
	for pack in packs:
		pack.boldness = 0.0
		pack.shake(1.0)
		for hound in pack.hounds:
			if is_instance_valid(hound):
				hound.senses.forget()


func _sleep(creatures: Array, on: bool) -> void:
	for creature: Creature in creatures:
		if is_instance_valid(creature):
			# Asleep but still hunting, it would keep the music and his nerves on edge.
			creature.senses.forget()
			creature.set_dormant(on)
