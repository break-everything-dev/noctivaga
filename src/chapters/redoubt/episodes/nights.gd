extends Episode
## Some nights of talking. The lamps go down, he sends the Word, and she is there.
##
## No two nights open alike: he calls; she calls first; she hums; the whole city says her words;
## her answer comes late and thin; and then there is no answer.

const _DARK := 0.75
## On the last night the scene does not end by itself before he has called this often.
const _FEWEST_CALLS := 4
## Seconds of doing nothing that mean he has stopped, and those before he has really tried.
const _STOPS_AFTER := 7.0
const _HESITATES_FOR := 25.0
const _LISTENS_FOR := 3.4
## The night when he sits on the floor. The old man has gone to bed; he would stand in the picture.
const _ALONE_AT := &"Floor"

@export var tower: Tower
@export var naani: AetherSource
## Where he spends the nights, in order. Each has a camera of the same name under Shots.
@export var places: Array[Marker3D] = []

var _night := 0


func play() -> void:
	chapter.player.murmurs.enabled = false
	chapter.player.lock(&"nights", true)
	chapter.aim_for(&"objective.keep_listening")
	Audio.ambience(&"tower", 6.0)
	tower.stop_instruments()
	chapter.play(&"nights", 3.0)
	Audio.intensity(0.0)
	await _open(0.42, &"idle")
	await _call(1.5, 2)
	await _talk(&"night_two")
	await _open(0.34, &"sit")
	naani.send_call()
	Speech.caption(&"caption.word_true", naani)
	await chapter.pause_for(4.0)
	await _call(0.0, 1)
	Audio.intensity(0.5)
	await _talk(&"night_five")
	await _open(0.28, &"sit")
	await _call(1.4, 0)
	Audio.sfx(&"hum_half")
	Speech.caption(&"caption.hum", naani)
	await chapter.pause_for(7.0)
	await _talk(&"night_nine")
	await _open(0.5, &"idle")
	Audio.sfx(&"crowd_far")
	Audio.ambience(&"crowd_far", 2.0)
	tower.dim(0.16, 5.0)
	await chapter.pause_for(2.5)
	await _talk(&"night_twelve")
	Audio.ambience(&"tower", 4.0)
	await _open(0.2, &"listen")
	Audio.intensity(0.0)
	await _call(4.2, 0)
	await _talk(&"failing")
	await _open(0.13, &"listen")
	await _lose_her()
	Game.veil.cover(1.2)
	await chapter.pause_for(1.3)
	chapter.player.unlock(&"nights")


## The lamps go down on one night and come up on another.
func _open(light: float, pose: StringName) -> void:
	Game.veil.cover(_DARK)
	await chapter.pause_for(_DARK + 0.1)
	var place := places[mini(_night, places.size() - 1)]
	_night += 1
	chapter.player.place_at(place.global_transform)
	chapter.player.play_animation(pose)
	tower.master.visible = place.name != _ALONE_AT
	var view := (chapter as StagedChapter).shot(String(place.name))
	view.make_current()
	tower.dim(light, 0.01)
	Game.veil.uncover(1.1)
	(chapter as StagedChapter).glide(view, view.get_child(0) as Node3D, 26.0)
	await chapter.pause_for(1.2)


## He sends the Word and waits. [param after] is how long it takes her; 0 if she called first. Each
## night he is shown a little less of the figure, until he beats it by heart.
func _call(after: float, help: int) -> void:
	await chapter.player.hearing.request_word(help)
	if after > 0.0:
		await chapter.pause_for(after)
		naani.send_call()
		Speech.caption(&"caption.word_true" if after < 3.0 else &"caption.word_faint", naani)
	await chapter.pause_for(4.0)


func _talk(beat: StringName) -> void:
	var seq := chapter.sequence()
	seq.shot(get_viewport().get_camera_3d(), 120.0)
	await (chapter as StagedChapter).tell_in(seq, beat)
	await seq.wait(0.8)
	await seq.finish()
	(chapter as StagedChapter).shot(String(places[_night - 1].name)).make_current()


## In the middle of a word.
func _lose_her() -> void:
	await chapter.pause_for(1.5)
	await chapter.say_once(&"ch1_650")
	chapter.play(&"", 0.0)
	Audio.ambience(&"", 0.05)
	await chapter.pause_for(2.4)
	await _call_all_night()
	await chapter.say_once(&"ch1_660")
	chapter.close_beat(&"cut_off")


## Again and again, into nothing, for as long as the player goes on with it. Nothing asks him to,
## and nothing tells him that it is enough. It is he who stops.
func _call_all_night() -> void:
	await chapter.player.hearing.request_word(0)
	var calls := 1
	var is_calling := true
	while is_calling:
		tower.dim(maxf(0.11 - 0.022 * (calls - 1), 0.03), 3.0)
		await chapter.pause_for(_LISTENS_FOR)
		var patience := _STOPS_AFTER if calls >= _FEWEST_CALLS else _HESITATES_FOR
		is_calling = await chapter.player.hearing.offer_word(patience, NightHearing.UNASKED)
		calls += 1
