extends Episode
## The morning after. The young men have gone, and he says what he is going to do.

@export var tower: Tower
@export var master_spot: Interactable
@export var lift: StoryArea
@export var desk: Marker3D
@export var window: Node3D


func play() -> void:
	chapter.player.camera.take_over(null)
	tower.dim(0.7, 0.01)
	Audio.ambience(&"tower", 2.0)
	tower.wake_instruments()
	tower.master.place_at(desk.global_transform)
	tower.master.play_animation(&"grieve")
	Game.veil.uncover(1.4)
	await chapter.pause_for(1.6)
	await chapter.say_once(&"ch1_670")
	await chapter.say_once(&"ch1_680")
	Audio.sfx(&"home_call", window)
	await chapter.pause_for(3.4)
	await chapter.say_once(&"ch1_690")
	chapter.close_beat(&"youths")
	chapter.aim_for(&"objective.choose")
	await (chapter as RedoubtChapter).until_used(master_spot)
	Audio.intensity(0.0)
	chapter.play(&"farewell", 5.0)
	tower.master.play_animation(&"talk_1")
	await chapter.tell_once(&"choice")
	await chapter.tell_once(&"compass")
	tower.master.play_animation(&"bow")
	chapter.aim_for(&"objective.go_to_gate")
	chapter.set_flag(&"may_go_down")
	await lift.until_reached()
