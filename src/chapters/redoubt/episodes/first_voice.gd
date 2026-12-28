extends Episode
## Every instrument stops, and he goes quiet, and then quieter. Somebody is saying good night.

@export var tower: Tower
@export var naani: AetherSource


func play() -> void:
	Audio.ambience(&"tower")
	tower.wake_instruments()
	await chapter.pause_for(2.0)
	tower.stop_instruments()
	tower.dim(0.55, 2.5)
	chapter.play(&"", 1.0)
	Audio.ambience(&"", 1.5)
	await chapter.pause_for(1.8)
	chapter.player.murmurs.enabled = false
	chapter.aim_for(&"objective.listen")
	await chapter.tell_once(&"hush")
	await _until_he_listens()
	tower.dim(0.22, 3.0)
	await chapter.tell_once(&"first_voice")
	tower.dim(0.5, 1.5)
	tower.master.play_animation(&"talk_2")
	await chapter.tell_once(&"ask_for_the_word")
	await _send_the_word()
	await chapter.tell_once(&"answered")


## Going quiet cannot be done for the player, so everything waits.
func _until_he_listens() -> void:
	var still_for := 0.0
	var until_hint := 14.0
	chapter.set_flag(&"may_listen")
	while still_for < 0.6:
		await get_tree().physics_frame
		var delta := get_physics_process_delta_time()
		still_for = still_for + delta if chapter.player.hearing.depth > 0.9 else 0.0
		until_hint -= delta
		if until_hint <= 0.0:
			until_hint = 14.0
			Events.hint_requested.emit(&"tutorial.listen")


func _send_the_word() -> void:
	chapter.aim_for(&"objective.send_the_word")
	Events.word_entry_finished.connect(_on_attempt)
	await chapter.player.hearing.request_word()
	Events.word_entry_finished.disconnect(_on_attempt)
	# Long enough to be sure that nothing will come.
	await chapter.pause_for(3.6)
	naani.send_call()
	Speech.caption(&"caption.word_true", naani)
	await chapter.pause_for(4.4)
	Audio.intensity(0.0)
	chapter.play(&"nights", 3.0)


func _on_attempt(success: bool) -> void:
	if not success:
		Speech.bark(&"word_fail_master", tower.master)
		Events.hint_requested.emit(&"tutorial.call_again")
