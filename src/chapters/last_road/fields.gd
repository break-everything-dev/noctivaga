class_name LastRoadFields
extends Node3D
## The Underground Fields: made light, real grass, and the first scene of the game over again.
##
## The gate, the woman with her back to him and how far off he is when she hears him are those of
## the prologue, to the metre. Two things differ. He can run now, and she turns round.

## Metres along the path: where the larks stop, and where she hears him.
const _QUIET_AT := 90.0
const _LATE_AT := 109.5
## Seconds of nothing after his last word.
const _NOTHING := 2.0
## Counted from the first note of her humming: she turns; the tune reaches the place where it has
## always stopped; it goes on; the credits.
const _TURNS := 1.6
const _TUNE_GOES_ON := 12.6
const _CREDITS := 32.4
## How long the gate waits for him to push it before it gives way by itself.
const _GATE_WAITS := 3.4
const _GRASS_GIVES_BACK := 0.85

@export var master: Extra
## In the dress of the first scene, with her hair down.
@export var naani: Extra
@export var gate: MeadowGate
## What the lit grass sends back into her face, which has the sun behind it.
@export var face_light: OmniLight3D
@export var statue: Interactable
## The path to her. It is longer than in the prologue: there is more to be said on it.
@export var way: Path3D

var _chapter: StagedChapter


func play(chapter: StagedChapter, _checkpoint: StringName) -> void:
	_chapter = chapter
	chapter.voices[&"monstruwacan"] = master
	chapter.voices[&"naani"] = naani
	Audio.ambience(&"fields", 2.0)
	Audio.music(&"fields", 2.0)
	chapter.aim_for(&"objective.the_gate")
	statue.used.connect(_look_at_the_statue)
	await _come_out()
	_hear_the_master()
	await _she_hears_him()
	await _the_gate()


## Out of the light, as in the first scene out of the black.
func _come_out() -> void:
	Game.veil.cover(0.0, LastRoad.evening())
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
	master.play_animation(&"talk_1")
	await _chapter.say_once(&"ch8_240")
	master.play_animation(&"idle")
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


## Her voice comes from as far away as it did then. What lies between them he crosses himself, in
## silence, as fast as he likes.
func _she_hears_him() -> void:
	await _until_walked(_QUIET_AT)
	Audio.music(&"", 3.5)
	Audio.ambience(&"", 4.0)
	await _until_walked(_LATE_AT)
	Speech.stop()
	await _chapter.say_once(&"ch8_260")
	await _chapter.until_near(naani, 3.4)


func _until_walked(metres: float) -> void:
	while way.curve.get_closest_offset(way.to_local(_chapter.player.global_position)) < metres:
		await _chapter.pause_for(0.1)


func _the_gate() -> void:
	Speech.stop()
	var player := _chapter.player
	# Nobody should be able to hold a button through this by accident; after it come the credits.
	var seq := _chapter.sequence(false)
	seq.shot(_chapter.shot("AsBefore"), 0.0, 1.4)
	seq.walk(player, _chapter.mark("BehindHer"), 1.4)
	await seq.wait(3.0)
	seq.shot(_chapter.shot("His"), 0.0)
	# She has not turned yet. Only he looks.
	Feeling.watch(player, naani)
	Feeling.smile(player, 0.35, 1.6)
	await seq.wait(1.2)
	await Speech.say(&"ch8_270", player)
	_chapter.close_beat(&"the_gate")
	await seq.wait(_NOTHING)
	# She hums it alone, and turns, and at the place where it stops she looks at him.
	seq.shot(_chapter.shot("Turning"), 0.0)
	Audio.music(&"ending", 0.0)
	await seq.wait(_TURNS)
	Feeling.smile(naani, 1.0, 3.2)
	seq.play(naani, &"turn")
	create_tween().tween_property(face_light, "light_energy", _GRASS_GIVES_BACK, 2.4)
	await seq.wait(2.7)
	_face_about()
	Feeling.meet(naani, player)
	Feeling.smile(player, 0.9, 1.5)
	seq.shot(_chapter.shot("Face"), 0.0)
	_chapter.glide(_chapter.shot("Face"), _chapter.shot("FaceNear"), 9.0)
	await seq.wait(_TUNE_GOES_ON - _TURNS - 2.7)
	await _go_through(seq)
	await seq.veil(true, 4.0, LastRoad.evening())
	await seq.finish(true)
	_chapter.finish()


## The turn is over: from here on she simply stands and looks at him.
func _face_about() -> void:
	var to := _chapter.player.global_position - naani.global_position
	naani.rotation.y = atan2(-to.x, -to.z)
	naani.reset_physics_interpolation()
	naani.rests = &"idle"
	naani.play_animation(&"idle")


## From where he first saw her. It sticks, and they go through it, he on the left.
func _go_through(seq: Sequence) -> void:
	var player := _chapter.player
	player.place_at(_chapter.mark("Left").global_transform)
	naani.place_at(_chapter.mark("Right").global_transform)
	face_light.light_energy = 0.0
	seq.shot(_chapter.shot("Wide"), 0.0)
	_chapter.glide(_chapter.shot("Wide"), _chapter.shot("WideFar"), 22.0)
	var arrived := seq.clock
	while seq.clock - arrived < _GATE_WAITS and not _is_pushing():
		await seq.wait(0.01)
	var waited := seq.clock - arrived
	gate.open()
	await seq.wait(1.3)
	seq.walk(player, _chapter.mark("LeftBeyond"), 0.85)
	seq.walk(naani, _chapter.mark("RightBeyond"), 0.85)
	await seq.wait(_CREDITS - _TUNE_GOES_ON - 5.5 - waited - 1.3)


## Nobody tells him how. If he remembers, it opens under his own hand.
func _is_pushing() -> bool:
	return Input.is_action_pressed(&"interact") or Input.is_action_pressed(&"move_forward")
