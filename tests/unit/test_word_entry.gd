extends GutTest
## The one puzzle language of the game: what counts as the Word and what does not.

const TRUE_WORD := preload("res://data/tuning/word/true.tres")
const HOLLOW := preload("res://data/tuning/word/hollow.tres")
const STUMBLING := preload("res://data/tuning/word/stumbling.tres")
const MUTE := preload("res://data/tuning/word/mute.tres")


func _judge(taps: Array[float], window: float = 0.22) -> WordEntry:
	var entry := WordEntry.new(TRUE_WORD, window)
	for time in taps:
		entry.check(time)
		entry.tap(time)
	return entry


func _tap_out(rhythm: WordRhythm) -> Array[float]:
	var taps: Array[float] = []
	taps.assign(Array(rhythm.beats))
	return taps


func test_the_word_is_the_word() -> void:
	assert_eq(_judge(_tap_out(TRUE_WORD)).state, WordEntry.State.DONE)


func test_it_may_begin_at_any_time() -> void:
	assert_eq(_judge([5.0, 5.9, 6.35, 6.8]).state, WordEntry.State.DONE)


func test_sloppy_but_right_is_right() -> void:
	assert_eq(_judge([0.0, 0.98, 1.3, 1.92]).state, WordEntry.State.DONE)


func test_a_slower_heart_is_forgiven() -> void:
	var slow: Array[float] = []
	for beat in TRUE_WORD.beats:
		slow.append(beat * 1.17)
	assert_eq(_judge(slow, 0.14).state, WordEntry.State.DONE)


func test_false_calls_never_pass() -> void:
	assert_ne(_judge(_tap_out(HOLLOW)).state, WordEntry.State.DONE)
	assert_ne(_judge(_tap_out(STUMBLING), 0.14).state, WordEntry.State.DONE)
	assert_ne(_judge(_tap_out(MUTE)).state, WordEntry.State.DONE)


func test_silence_after_a_beat_fails() -> void:
	var entry := _judge([0.0, 0.9])
	entry.check(1.4)
	assert_eq(entry.state, WordEntry.State.TAPPING)
	entry.check(1.7)
	assert_eq(entry.state, WordEntry.State.FAILED)


func test_reports_how_far_off_a_tap_was() -> void:
	assert_almost_eq(_judge([0.0, 1.0]).last_offset, 0.1, 0.001)
	assert_almost_eq(_judge([0.0, 0.8]).last_offset, -0.1, 0.001)


func test_difficulty_and_assist_widen_the_window() -> void:
	Settings.set_value(&"game.difficulty", "lone")
	assert_almost_eq(Balance.word_window(), 0.14, 0.001)
	Settings.set_value(&"game.difficulty", "wanderer")
	assert_almost_eq(Balance.word_window(), 0.35, 0.001)
	Settings.set_value(&"game.rhythm_forgiveness", 1.0)
	assert_almost_eq(Balance.word_window(), 0.5, 0.001)
	Settings.reset()


func test_playback_finds_every_beat_once() -> void:
	var heard := 0
	var time := -0.001
	while time < 3.0:
		heard += TRUE_WORD.beats_between(time, time + 0.016).size()
		time += 0.016
	assert_eq(heard, 4)
