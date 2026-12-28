class_name LastRoadFields
extends Node3D
## The Underground Fields: made light, real grass, and the gate from the first scene, hung badly
## on purpose. In the first scene he walked. She turns round this time.

## Seconds of nothing after his last word.
const _NOTHING := 2.0
## When the credits come, counted from the first note of her humming.
const _CREDITS := 32.4
## When the tune reaches the place where it has always stopped, and when it goes on.
const _TUNE_STOPS := 10.8
const _TUNE_GOES_ON := 12.6

@export var master: Extra
@export var naani: Naani
@export var gate: MeadowGate
@export var statue: Interactable

var _chapter: StagedChapter


func play(chapter: StagedChapter, _checkpoint: StringName) -> void:
	_chapter = chapter
	chapter.voices[&"monstruwacan"] = master
	chapter.voices[&"naani"] = naani
	naani.remove_from_group(Bond.COMPANION_GROUP)
	naani.set_following(false)
	naani.life.process_mode = PROCESS_MODE_DISABLED
	naani.play_animation(&"idle")
	Audio.ambience(&"fields", 2.0)
	Audio.music(&"fields", 2.0)
	chapter.aim_for(&"objective.the_gate")
	statue.used.connect(_look_at_the_statue)
	await _come_out()
	_hear_the_master()
	await _come_to_the_gate()


## Out of the white, as in the first scene out of the black.
func _come_out() -> void:
	Game.veil.cover(0.0, Color.WHITE)
	_chapter.player.lock(&"light", true)
	await _chapter.pause_for(1.2)
	Game.veil.uncover(4.0)
	await _chapter.pause_for(2.2)
	_chapter.player.unlock(&"light")
	await _chapter.say_once(&"ch8_220")
	await _chapter.say_once(&"ch8_230")


func _hear_the_master() -> void:
	await _chapter.until_near(master, 8.0)
	_chapter.player.head_look(master)
	await _chapter.say_once(&"ch8_240")
	_chapter.player.head_look(null)
	await _chapter.pause_for(2.5)
	await _chapter.say_once(&"ch8_250")
	_chapter.close_beat(&"fields")


func _look_at_the_statue(_by: Node3D) -> void:
	Events.thing_found.emit(&"statue")
	var seq := _chapter.sequence()
	await seq.shot(_chapter.shot("Statue"), 1.4, 1.4)
	_chapter.glide(_chapter.shot("Statue"), _chapter.shot("StatueNear"), 6.0)
	await seq.wait(5.0)
	await seq.finish()


func _come_to_the_gate() -> void:
	# The tune and the larks are gone by the time he lays his hand on it.
	await _chapter.until_near(gate, 7.0)
	Audio.music(&"", 3.0)
	while not gate.is_open:
		await _chapter.pause_for(0.1)
	await _chapter.pause_for(0.9)
	Audio.ambience(&"", 2.5)
	await _chapter.pause_for(0.9)
	await _the_gate()


func _the_gate() -> void:
	Speech.stop()
	# Nobody should be able to hold a button through this by accident; after it come the credits.
	var seq := _chapter.sequence()
	seq.shot(_chapter.shot("Behind"), 0.0, 2.2)
	seq.walk(_chapter.player, _chapter.mark("Threshold"), 1.1)
	await seq.wait(3.4)
	await seq.say(&"ch8_260", naani)
	seq.shot(_chapter.shot("His"), 0.0)
	await seq.wait(0.8)
	if not seq.skipped:
		await Speech.say(&"ch8_270", _chapter.player)
	_chapter.close_beat(&"the_gate")
	seq.shot(_chapter.shot("Turning"), 0.0)
	_chapter.glide(_chapter.shot("Turning"), _chapter.shot("Face"), 12.0)
	await seq.wait(_NOTHING)
	# She hums it alone, and turns, and at the place where it stops she looks at him.
	Audio.music(&"ending", 0.0)
	await seq.wait(3.4)
	seq.play(naani, &"turn")
	await seq.wait(_TUNE_STOPS - 3.4)
	seq.walk(_chapter.player, _chapter.mark("WithHer"), 0.9)
	await seq.wait(_TUNE_GOES_ON - _TUNE_STOPS)
	seq.shot(_chapter.shot("Fields"), 0.0)
	_chapter.glide(_chapter.shot("Fields"), _chapter.shot("FieldsFar"), 24.0)
	await seq.wait(1.5)
	seq.play(naani, &"embrace")
	await seq.wait(_CREDITS - _TUNE_GOES_ON - 5.5)
	await seq.veil(true, 4.0, Color.WHITE)
	await seq.finish(true)
	_chapter.finish()
