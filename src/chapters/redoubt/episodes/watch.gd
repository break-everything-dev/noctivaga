extends Episode
## He wakes, is teased about the sun, and takes the watch at the Great Spy-Glass.

## So many things have to be found before the chapter moves on. The rest may be.
const _ENOUGH := 4
## Nobody is kept at the Glass longer than this against his will.
const _LONGEST := 40.0

@export var tower: Tower
@export var glass: GreatSpyGlass
@export var glass_spot: Interactable
@export var vista: Vista
## Stands only in the first picture.
@export var redoubt: GreatRedoubt
@export var outside_view: Camera3D
@export var east: Node3D


func play() -> void:
	tower.wake_instruments()
	tower.lamps = 1.0
	Audio.ambience(&"tower")
	Audio.intensity(0.0)
	chapter.play(&"redoubt", 6.0)
	if not chapter.has_told(&"wake"):
		await _wake_up()
	redoubt.queue_free()
	for line: StringName in [&"ch1_060", &"ch1_070", &"ch1_080"]:
		await chapter.say_once(line)
	chapter.close_beat(&"greeting")
	chapter.aim_for(&"objective.take_the_watch")
	await (chapter as RedoubtChapter).until_used(glass_spot)
	await _look()


## The city from outside, and the one man in it who believes in the sun.
func _wake_up() -> void:
	var staged := chapter as StagedChapter
	var seq := chapter.sequence()
	# The game lifts its own curtain a frame after a chapter begins; this scene starts in the dark.
	await get_tree().process_frame
	await get_tree().process_frame
	await seq.veil(true, 0.0)
	chapter.player.rest()
	await seq.wait(1.2)
	if not seq.skipped:
		await chapter.say_once(&"ch1_010")
	vista.show_land(true)
	outside_view.environment = vista.air()
	redoubt.visible = true
	seq.shot(outside_view, 60.0)
	seq.veil(false, 1.6)
	await seq.wait(0.8)
	if not seq.skipped:
		await chapter.say_once(&"ch1_020")
	chapter.close_beat(&"wake")
	await seq.veil(true, 0.7)
	redoubt.visible = false
	vista.show_land(false)
	var lids := Eyelids.of(chapter.player)
	seq.shot(staged.shot("Eyes"), 60.0)
	seq.veil(false, 0.9)
	await seq.wait(0.5)
	if lids != null:
		lids.open_slowly()
	await seq.wait(2.3)
	seq.shot(staged.shot("Notes"), 60.0)
	if not seq.skipped:
		tower.master.play_animation(&"talk_1")
		await chapter.say_once(&"ch1_030")
	seq.shot(staged.shot("Waking"), 60.0)
	if not seq.skipped:
		await chapter.say_once(&"ch1_050")
	if lids != null:
		lids.queue_free()
	Audio.intensity(0.5)
	await seq.finish()


func _look() -> void:
	var seq := chapter.sequence(true, false)
	vista.show_land(true)
	glass.open(vista.air())
	Audio.intensity(1.0)
	glass.found.connect(_on_found)
	chapter.say_once(&"ch1_090")
	var has_laughed := false
	var been_there := 0.0
	while glass.is_open and not seq.skipped:
		await get_tree().process_frame
		been_there += get_process_delta_time()
		if been_there > _LONGEST and not glass.may_close:
			glass.may_close = true
			chapter.teach(&"prompt.leave_spyglass")
		if glass.found_count() >= _ENOUGH and not Speech.is_speaking() and not has_laughed:
			has_laughed = true
			await seq.wait(1.6)
			await _laugh()
			glass.may_close = true
			chapter.teach(&"prompt.leave_spyglass")
		if has_laughed and glass.found_count() == glass.targets.size() and not Speech.is_speaking():
			await seq.wait(2.5)
			glass.close()
	glass.close()
	vista.show_land(false)
	if not chapter.has_told(&"laughter") and not seq.skipped:
		_laugh()
	Audio.intensity(0.0)
	await seq.finish()


func _on_found(id: StringName) -> void:
	chapter.tell_once(id)


func _laugh() -> void:
	Audio.sfx(&"great_laughter", east)
	await chapter.pause_for(2.2)
	await chapter.tell_once(&"laughter")
