class_name FilmCrew
extends Node
## Films what the autopilot plays: a still every few seconds of game time, and beside each still
## what a player knows and hears at that moment. Started with [code]--film=EVERY[,FROM[,UNTIL]]
## --out=DIR[/code] together with [code]--autoplay[/code]; see tools/qa/film.sh.
##
## Nothing is drawn between the stills, so a chapter costs little more than its stills do. Before
## each still a few cheap frames are drawn ([constant _RUN_UP]), because smoke, embers and the
## eye"s adaptation to the light only live while something is drawn; then the scene stands still
## while fog and shadows settle.
##
## Every still is a numbered PNG and one line of [code]film.jsonl[/code] in the folder.

const LIST := "film.jsonl"

## Seconds before a still in which drawing goes on, and how many frames are drawn in them.
const _RUN_UP := 1.0
const _RUN_UP_FRAMES := 3
const _RUN_UP_SCALE := 0.25
const _SETTLE_FRAMES := 3
## Seconds a caption or a sound is remembered for the strip under the picture.
const _MEMORY := 3.0

var _every := 0.0
var _from := 0.0
var _until := INF
var _folder := ""
var _list: FileAccess
var _clock := 0.0
var _next := 0.0
var _drawn := 0
var _count := 0
var _is_exposing := false
## The scale the settings ask for, while the run-up draws at a smaller one.
var _full_scale := 1.0
var _speech := ""
var _hint := ""
var _hint_at := -INF
var _objective := ""
var _checkpoint: StringName = &""
var _heard: Array[Dictionary] = []


func _ready() -> void:
	var line := CommandLine.current()
	_every = maxf(line.film[0], 0.2)
	_from = line.film[1] if line.film.size() > 1 else 0.0
	_until = line.film[2] if line.film.size() > 2 else INF
	_folder = line.out
	DirAccess.make_dir_recursive_absolute(_folder)
	_list = FileAccess.open(_folder.path_join(LIST), FileAccess.WRITE)
	_next = maxf(_from, _RUN_UP)  # nobody has moved yet in the first moment
	RenderingServer.render_loop_enabled = false
	# The engine still draws, unseen, whenever something has been sent to the graphics card; and in
	# a moving scene that is every frame. Without its 3D part that costs nothing.
	get_viewport().disable_3d = true
	_listen()


func _physics_process(delta: float) -> void:
	if Game.chapter == null or Game.chapter.player == null or _is_exposing:
		return
	_clock += delta
	var left := _next - _clock
	if left > 0.0 and left <= _RUN_UP:
		_run_up(1.0 - left / _RUN_UP)
	if left <= 0.0:
		await _take()
		_next += _every
		_drawn = 0
		if _next > _until:
			get_tree().quit(0)


## Draws small frames that each let a stretch of time pass for particles.
func _run_up(progress: float) -> void:
	if _drawn > floori(progress * _RUN_UP_FRAMES):
		return
	if _drawn == 0:
		_full_scale = get_viewport().scaling_3d_scale
		get_viewport().scaling_3d_scale = _RUN_UP_SCALE
	get_viewport().disable_3d = false
	RenderingServer.force_draw(false, _RUN_UP / _RUN_UP_FRAMES)
	get_viewport().disable_3d = true
	_drawn += 1


func _take() -> void:
	_is_exposing = true
	if _drawn > 0:
		get_viewport().scaling_3d_scale = _full_scale
	get_viewport().disable_3d = false
	RenderingServer.render_loop_enabled = true
	var was_paused := get_tree().paused
	get_tree().paused = true
	for frame in _SETTLE_FRAMES:
		await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	get_tree().paused = was_paused
	RenderingServer.render_loop_enabled = false
	get_viewport().disable_3d = true
	_count += 1
	var file := "%04d.png" % _count
	picture.save_png(_folder.path_join(file))
	_list.store_line(JSON.stringify(_notes(file)))
	_list.flush()
	_is_exposing = false


func _notes(file: String) -> Dictionary:
	var player := Game.chapter.player
	var at := player.global_position
	_heard = _heard.filter(func(sound: Dictionary) -> bool: return _clock - sound["t"] < _MEMORY)
	return {
		"file": file,
		"t": snappedf(_clock, 0.1),
		"chapter": Game.chapter.chapter_id,
		"checkpoint": _checkpoint,
		"at": [snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)],
		"vigour": roundi(player.vigour.ratio() * 100.0),
		"charge": roundi(player.diskos.charge),
		"spinning": player.diskos.spinning,
		"lit": snappedf(player.exposure(), 0.01),
		"hunted_by": player.hunters.near(at, INF).size(),
		"scene": player.is_locked(),
		"speech": _speech,
		"hint": _hint if _clock - _hint_at < _MEMORY else "",
		"objective": _objective,
		"music": Audio.music_cue(),
		"ambience": Audio.ambience_id(),
		"heard": _heard.map(func(sound: Dictionary) -> String: return sound["what"]),
	}


# --- What the player hears ---


func _listen() -> void:
	Events.speech_started.connect(_on_speech_started)
	Events.speech_finished.connect(func(_id: StringName) -> void: _speech = "")
	Events.checkpoint_reached.connect(func(id: StringName) -> void: _checkpoint = id)
	Events.objective_changed.connect(func(id: StringName) -> void: _objective = tr(id))
	Events.captioned.connect(func(text: String, _at: Variant) -> void: _remember("[%s]" % text))
	Events.hint_requested.connect(_on_hint_requested)
	Audio.sounded.connect(func(id: StringName) -> void: _remember(String(id)))


func _on_speech_started(line: Dictionary) -> void:
	_speech = "%s: %s" % [line.get("speaker", "?"), line["text"]]
	if line.has("prompt"):
		_on_hint_requested(StringName(line["prompt"] as String))


func _on_hint_requested(id: StringName) -> void:
	_hint = tr(id)
	_hint_at = _clock


func _remember(what: String) -> void:
	for sound in _heard:
		if sound["what"] == what:
			sound["t"] = _clock
			return
	_heard.append({"t": _clock, "what": what})
