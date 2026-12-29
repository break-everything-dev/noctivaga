class_name Autopilot
extends Node
## Plays the game by itself along each chapter's [AutoPath], through real input. Started with
## [code]--autoplay[/code].
##
## Every event becomes one line, [code]AUTOPLAY {json}[/code], so that scripts can judge a run.
## [code]--manner[/code] makes it another kind of player (see [AutopilotManner]), and
## [code]--watch[/code] makes it watch the scenes that it would otherwise skip.
##
## The process ends with 0 if everything asked for was finished, and with 1 after a stall or when
## the same checkpoint destroys it again and again.

## Chapters whose rule is not to run. Whoever does must not arrive as if there were none.
const _RUNNING_COSTS: Array[StringName] = [&"circle"]
const _DEATHS_ALLOWED := 4
## Waiting for a chapter flag longer than this means the story is stuck.
const _STORY_PATIENCE := 240.0
## Seconds without a word after which someone who watches a scene looks about, and gives up on it.
const _LOOKS_ABOUT_AFTER := 3.0
const _SILENCE_ENDURED := 45.0
## Metres from the place where he waits for a flag that send him back to it.
const _STRAYS_BY := 1.5
## Words sent one after another without a voice in between, after which it stops calling.
const _WORDS_IN_VAIN := 5
## What a player in a hurry does not do.
const _IMPATIENT_WITH: Array[AutoPoint.Action] = [
	AutoPoint.Action.WAIT, AutoPoint.Action.WAIT_DARK, AutoPoint.Action.CROUCH
]

## The shortest frame, in microseconds. Without a screen a run would race through thousands of
## frames a second, and Godot frees the volumes of a sound two frames after a change: the sound
## thread may still be reading them then, and the engine crashes (seen in 4.7.2, AudioServer::update
## and _mix_step). A game with a picture never comes near it.
const _SHORTEST_FRAME := 3000

var _hands := AutopilotHands.new()
var _legs := AutopilotLegs.new(_hands)
var _fighter := AutopilotFighter.new()
var _manner := AutopilotManner.new(CommandLine.current().manner)
var _skips_scenes := not CommandLine.current().has_flag("watch")
var _points: Array[AutoPoint] = []
var _index := 0
var _frame_began := 0
var _clock := 0.0
var _on_point_for := 0.0
var _waited := 0.0
var _has_acted := false
var _silent_since := 0.0
var _deaths: Dictionary[StringName, int] = {}
var _last_checkpoint: StringName = &""
var _only_chapter: StringName = &""
var _has_started := false
var _is_over := false
## Toggled buttons are left alone until then, so that one press has time to take effect.
var _next_toggle := 0.0
var _is_tapping_word := false
var _word_attempt := 0
var _words_in_vain := 0


func _ready() -> void:
	var line := CommandLine.current()
	seed(1)  # so that a moment seen in one run can be found again in the next
	TimeFlow.set_speed(line.autoplay_speed)
	_fighter.setup(_hands, _legs, _manner)
	add_child(_fighter)
	_listen()
	_only_chapter = line.chapter
	Game.last_chapter = line.chapter
	var first := line.chapter if line.chapter != &"" else Game.chapter_ids()[0]
	Game.goto_chapter(first, line.checkpoint)


func _process(_delta: float) -> void:
	OS.delay_usec(maxi(0, _SHORTEST_FRAME - (Time.get_ticks_usec() - _frame_began)))
	_frame_began = Time.get_ticks_usec()


func _physics_process(delta: float) -> void:
	_clock += delta
	if _is_over or Game.chapter == null or Game.chapter.player == null or _points.is_empty():
		return
	var player := Game.chapter.player
	if player.is_locked():
		_sit_through_scene()
		return
	_hands.release(&"skip")
	_silent_since = _clock
	_on_point_for += delta
	if _manner.is_asleep(delta):
		_legs.stop()
		return
	if _on_point_for > _patience():
		_fail("stall", {"point": _points[_index].name, "at": _where(player)})
	elif not _fighter.act(player, delta):
		_follow_path(player, delta)


# --- The way ---


func _follow_path(player: Player, delta: float) -> void:
	if _index >= _points.size():
		_legs.stop()
		return
	var point := _points[_index]
	var offset := (point.global_position - player.global_position) * Vector3(1.0, 0.0, 1.0)
	_set_gait(player, point.gait)
	if offset.length() > point.arrive_radius and (not _has_acted or _has_strayed(point, offset)):
		var way := _manner.bend(offset, delta)
		_legs.go(player, player.global_position + way, _push_for(point.gait), delta)
		return
	_legs.stop()
	if not _has_acted:
		_has_acted = true
		_waited = 0.0
		_do(player, point)
	_waited += delta
	if _is_done(player, point):
		_log("point", {"name": point.name, "at": _where(player)})
		_index += 1
		_on_point_for = 0.0
		_has_acted = false


## Somebody he waits beside may walk on, and the House pulls at him while he stands.
func _has_strayed(point: AutoPoint, offset: Vector3) -> bool:
	return (
		point.action == AutoPoint.Action.WAIT_FLAG
		and offset.length() > point.arrive_radius + _STRAYS_BY
	)


func _do(player: Player, point: AutoPoint) -> void:
	match point.action:
		AutoPoint.Action.SPIN:
			_set_spin(player, true)
		AutoPoint.Action.STOP_SPIN:
			_set_spin(player, false)
		AutoPoint.Action.INTERACT:
			_hands.hold(&"interact")
		AutoPoint.Action.THROW:
			_throw(player)
		AutoPoint.Action.WORD:
			_send_word()
		AutoPoint.Action.STRIKE:
			_hands.tap(&"strike")
		AutoPoint.Action.ROAR:
			_hands.hold(&"strike")
		AutoPoint.Action.HAND:
			_hands.hold(&"hand")


func _is_done(player: Player, point: AutoPoint) -> bool:
	if _manner.hurries and point.action in _IMPATIENT_WITH:
		return true
	match point.action:
		AutoPoint.Action.WAIT_FLAG:
			return Game.chapter.has_flag(point.flag)
		AutoPoint.Action.WAIT_DARK:
			return _waited >= point.seconds and player.exposure() < 0.15
		AutoPoint.Action.INTERACT:
			if _waited < maxf(point.seconds, 0.8):
				return false
			_hands.release(&"interact")
		AutoPoint.Action.ROAR:
			if _waited < 1.6:
				return false
			_hands.release(&"strike")
		AutoPoint.Action.WORD:
			return _waited >= maxf(point.seconds, 3.0)
	return _waited >= point.seconds


func _throw(player: Player) -> void:
	if _index + 1 < _points.size():
		_legs.look(player, _points[_index + 1].global_position)
	_hands.hold(&"throw")
	await get_tree().create_timer(0.5, false, true).timeout
	_hands.release(&"throw")


func _send_word() -> void:
	_hands.hold(&"listen")
	await get_tree().create_timer(0.6, false, true).timeout
	if not _is_tapping_word:
		_hands.tap(&"call")
	await get_tree().create_timer(2.3, false, true).timeout
	_hands.release(&"listen")


func _set_gait(player: Player, asked: AutoPoint.Gait) -> void:
	var gait := AutoPoint.Gait.SPRINT if _manner.hurries else asked
	var crouched := gait == AutoPoint.Gait.CROUCH or gait == AutoPoint.Gait.DARK_CROUCH
	if gait == AutoPoint.Gait.DARK_CROUCH:
		_set_spin(player, false)
	if crouched != (player.stance == Player.Stance.CROUCH) and _clock > _next_toggle:
		_next_toggle = _clock + 0.4
		_hands.tap(&"crouch")
	if gait == AutoPoint.Gait.SPRINT:
		_hands.hold(&"sprint")
	else:
		_hands.release(&"sprint")


func _set_spin(player: Player, on: bool) -> void:
	if player.diskos.spinning != on and _clock > _next_toggle:
		_next_toggle = _clock + 0.4
		_hands.tap(&"spin")


## A stick only half pushed makes a walk, whatever else is held.
func _push_for(gait: AutoPoint.Gait) -> float:
	return 0.55 if gait == AutoPoint.Gait.WALK and not _manner.hurries else 1.0


func _patience() -> float:
	if _index >= _points.size() or _points[_index].action == AutoPoint.Action.WAIT_FLAG:
		return _STORY_PATIENCE
	return _points[_index].patience


# --- Scenes ---


## Skips cutscenes (or watches them, see [method _watch]), and beats the Word where the story asks
## for it.
func _sit_through_scene() -> void:
	_legs.stop()
	if _is_tapping_word:
		return
	if _skips_scenes:
		_hands.hold(&"skip")
	else:
		_watch()


## Looks about when nobody speaks, as with the Great Spy-Glass, and skips what never ends.
func _watch() -> void:
	if Speech.is_speaking():
		_silent_since = _clock
	var silence := _clock - _silent_since
	if silence > _SILENCE_ENDURED:
		_hands.hold(&"skip")
	elif silence > _LOOKS_ABOUT_AFTER:
		_hands.lean(&"look_left", &"look_right", sin(silence * 0.35))
		_hands.lean(&"look_up", &"look_down", 0.5 * sin(silence * 0.8))


func _on_word_entry_started(rhythm: WordRhythm) -> void:
	# A failed attempt starts the entry anew; the beats of the old one must not fall into it.
	_word_attempt += 1
	if _words_in_vain >= _WORDS_IN_VAIN:
		_is_tapping_word = false
		return
	var attempt := _word_attempt
	_is_tapping_word = true
	if _word_attempt == 1 and _manner.is_asked():
		# The game has all the time in the world. It must still be listening when he comes back.
		await get_tree().create_timer(AutopilotManner.NAP, false, true).timeout
	await get_tree().create_timer(0.8, false, true).timeout
	for index in rhythm.beats.size():
		if attempt != _word_attempt:
			return
		_hands.tap(&"call")
		if index + 1 < rhythm.beats.size():
			var gap := rhythm.beats[index + 1] - rhythm.beats[index]
			await get_tree().create_timer(gap, false, true).timeout
	_is_tapping_word = false


# --- Report ---


func _listen() -> void:
	Events.chapter_started.connect(_on_chapter_started)
	Events.chapter_finished.connect(_on_chapter_finished)
	Events.title_entered.connect(_finish)
	Events.player_destroyed.connect(_on_player_destroyed)
	Events.checkpoint_reached.connect(_on_checkpoint_reached)
	Events.word_entry_started.connect(_on_word_entry_started)
	Events.player_hurt.connect(
		func(amount: float, _source: Node) -> void: _log("hurt", {"amount": amount})
	)
	Events.word_sent.connect(
		func(_at: Vector3, true_word: bool, _source: Node) -> void:
			_words_in_vain += 1
			_log("word", {"true": true_word})
	)
	Events.speech_started.connect(
		func(line: Dictionary) -> void:
			_words_in_vain = 0
			_log("speech", {"id": line["id"]})
			if line.has("prompt"):
				_on_asked(StringName(line["prompt"] as String))
	)
	Events.hint_requested.connect(_on_asked)
	Events.objective_changed.connect(func(id: StringName) -> void: _log("objective", {"id": id}))
	Events.landmark_seen.connect(func(id: StringName) -> void: _log("landmark", {"id": id}))
	Events.thing_found.connect(func(id: StringName) -> void: _log("found", {"id": id}))
	Events.cutscene_changed.connect(func(active: bool) -> void: _log("scene", {"active": active}))
	Events.awareness_changed.connect(_on_awareness_changed)


func _on_asked(id: StringName) -> void:
	_log("hint", {"id": id})
	_manner.is_asked()


func _on_awareness_changed(creature: Node3D, state: Senses.Awareness) -> void:
	var details := {"who": creature.name, "state": Senses.Awareness.find_key(state)}
	if Game.chapter != null and Game.chapter.player != null:
		var player := Game.chapter.player
		details["metres"] = roundi(player.global_position.distance_to(creature.global_position))
	_log("awareness", details)


func _on_chapter_started(id: StringName) -> void:
	_hands.let_go()
	_points = Game.chapter.auto_path.points() if Game.chapter.auto_path != null else []
	_index = Game.chapter.auto_path.next_index(Game.chapter.player.global_position)
	_on_point_for = 0.0
	_has_acted = false
	if not _has_started:
		_has_started = true
		_clock = 0.0  # loading does not count
	_log("chapter", {"id": id, "checkpoint": _last_checkpoint, "points": _points.size()})
	if _points.is_empty():
		_fail("no_path", {"id": id})


func _on_chapter_finished(id: StringName) -> void:
	_log("chapter_finished", {"id": id})
	_points = []
	if id == _only_chapter:
		_finish()


func _on_checkpoint_reached(id: StringName) -> void:
	_last_checkpoint = id
	_manner.forget()
	_log("checkpoint", {"id": id})


func _on_player_destroyed(cause: StringName) -> void:
	_deaths[_last_checkpoint] = _deaths.get(_last_checkpoint, 0) + 1
	_manner.learn()
	_log("destroyed", {"cause": cause, "count": _deaths[_last_checkpoint]})
	if _deaths[_last_checkpoint] >= _DEATHS_ALLOWED:
		_fail("death_loop", {"checkpoint": _last_checkpoint, "cause": cause})


func _finish() -> void:
	if _is_over:
		return
	if not _has_started:
		_fail("nothing_played", {})
	elif _manner.name == &"runner" and _only_chapter in _RUNNING_COSTS and _deaths.is_empty():
		_fail("running_cost_nothing", {})
	else:
		_is_over = true
		_log("done", {"missing_sounds": Audio.missing_ids().size(), "missing": Audio.missing_ids()})
		get_tree().quit(0)


func _fail(reason: String, details: Dictionary) -> void:
	if not _is_over:
		_is_over = true
		details["reason"] = reason
		_log("failed", details)
		get_tree().quit(1)


func _log(event: String, details: Dictionary) -> void:
	var entry := {"t": snappedf(_clock, 0.01), "event": event}
	entry.merge(details)
	print("AUTOPLAY ", JSON.stringify(entry))


func _where(player: Player) -> Array[float]:
	var at := player.global_position
	return [snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)]
