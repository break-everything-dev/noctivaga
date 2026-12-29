extends GutTest
## Leaving a chapter in the middle of a scene must leave nothing of the scene behind: no bars, no
## line spoken in the next place, nobody who goes on with it.


func before_each() -> void:
	Speech.open()


func after_each() -> void:
	Speech.leave()
	Speech.open()


func test_a_scene_that_is_left_does_not_go_on() -> void:
	var went_on := [false]
	var scene := func() -> void:
		await Speech.say(&"ch1_020")
		await Speech.say(&"ch1_030")
		went_on[0] = true
	scene.call()
	assert_true(Speech.is_speaking())
	Speech.leave()
	Speech.open()
	await wait_process_frames(3)
	assert_false(Speech.is_speaking(), "the second line is not spoken after all")
	assert_false(went_on[0] as bool)


func test_the_line_being_spoken_may_end_across_the_dark() -> void:
	var heard: Array[StringName] = []
	var note := func(line: Dictionary) -> void: heard.append(line["id"] as StringName)
	Events.speech_started.connect(note)
	Speech.say(&"ch1_020")
	Speech.say(&"ch1_030")
	Speech.leave(true)
	Speech.open()
	assert_true(Speech.is_speaking(), "it is not cut off")
	Speech.say(&"ch2_010")
	Speech.stop()
	await wait_process_frames(2)
	Speech.say(&"ch2_010")
	Events.speech_started.disconnect(note)
	assert_eq(heard, [&"ch1_020", &"ch2_010"] as Array[StringName], "the old queue is forgotten")


func test_nobody_speaks_while_the_stage_is_changed() -> void:
	Speech.leave()
	Speech.say(&"ch1_020")
	assert_false(Speech.is_speaking())
	Speech.open()
	Speech.say(&"ch1_030")
	assert_true(Speech.is_speaking())
