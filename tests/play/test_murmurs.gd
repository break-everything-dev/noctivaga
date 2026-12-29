extends GutTest
## What he says by himself, and how the music learns of danger.

var _stage: TestStage
var _spoken: Array[StringName]


func before_each() -> void:
	Speech.stop()
	_spoken = []
	Events.speech_started.connect(_on_speech_started)
	_stage = TestStage.new()
	add_child_autofree(_stage)
	await _stage.run(16.0)


func after_each() -> void:
	Events.speech_started.disconnect(_on_speech_started)
	Speech.stop()
	Audio.intensity(0.0)


func _on_speech_started(line: Dictionary) -> void:
	_spoken.append(StringName(line.get("set", "") as String))


func _hunter() -> Node3D:
	var hunter := Node3D.new()
	hunter.position = Vector3(0, 0, -9)
	_stage.add_child(hunter)
	Events.awareness_changed.emit(hunter, Senses.Awareness.HUNTING)
	return hunter


func test_he_remarks_on_being_hunted_but_does_not_chatter() -> void:
	var hunter := _hunter()
	await _stage.run(1.0)
	hunter.queue_free()
	await _stage.run(1.0)
	assert_eq(_spoken, [&"spotted"] as Array[StringName], "the escape comes too soon to mention")


func test_he_is_silent_where_a_chapter_wants_silence() -> void:
	_stage.player.murmurs.enabled = false
	_hunter()
	await _stage.run(0.5)
	assert_eq(_spoken.size(), 0)


func test_idle_thoughts_need_a_long_quiet_walk() -> void:
	_stage.player.murmurs.idle_set = &"idle_dunes"
	_stage.hands.hold(&"move_forward")
	await _stage.run(30.0)
	assert_eq(_spoken.size(), 0)
	await _stage.run(16.0)
	assert_eq(_spoken, [&"idle_dunes"] as Array[StringName])


func test_danger_rises_fast_and_sinks_slowly() -> void:
	var tension := _stage.player.tension
	var hunter := _hunter()
	await _stage.run(1.0)
	assert_almost_eq(tension.level, 0.65, 0.02)
	hunter.queue_free()
	await _stage.run(1.0)
	assert_gt(tension.level, 0.45)
	await _stage.run(5.0)
	assert_eq(tension.level, 0.0)


func test_nothing_fills_the_silence_after_a_story_line() -> void:
	Speech.say(&"ch3_130")
	await _stage.run(9.0)
	assert_false(Speech.is_speaking())
	assert_false(Speech.bark(&"idle_dunes"), "the line still hangs in the air")
	await _stage.run(21.0)
	assert_true(Speech.bark(&"idle_dunes"))
