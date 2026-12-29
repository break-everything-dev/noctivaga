extends Episode
## The vale beneath the Watcher of the North-East, in three beats.
##
## In, and the great ear is still. Halfway, stones come down that are none of his doing: the ear
## turns, and the light under its crown passes over the vale and over him. Whoever stands still is
## a stone too. Then two ways out: bare rock, short and loud, or the ash, long and quiet. If it
## wakes, the Land comes, and there is only running.

const CAUGHT := &"caught_by_ear"
## How far the falling stones stir it: enough to quiver, with room for somebody who stands still.
const _SLIDE := 0.64
const _AFTERWARDS := 0.2
const _TURNS_FOR := 1.6
## Metres behind him, on the way he came, at which the two packs appear when the ear has woken.
const _COME_FROM: Array[float] = [40.0, 58.0]
## Seconds between two times that it tells them where he is.
const _TELLS_EVERY := 3.0

@export var ear: WatcherEar
@export var way_in: StoryArea
@export var way_out: StoryArea
## Where the hillside gives way.
@export var loose_stones: StoryArea
@export var slope: Node3D
@export var light: PassingLight
## Hounds that come when the ear wakes, and only then.
@export var alarm: Node3D

var _is_over := false
var _until_told := 0.0
## The beast itself, which stands in the region and shows what the ear hears.
var _watcher: Watcher


func _prepare() -> void:
	_watcher = chapter.region.get_node(^"SetPieces/watcher_ne") as Watcher
	_set_alarm(false)
	ear.is_listening = false
	way_in.reached.connect(_on_way_in_reached)
	way_out.reached.connect(_on_way_out_reached)
	loose_stones.reached.connect(_on_stones_loosened)
	light.passed.connect(_on_light_passed)
	ear.uneasy.connect(_on_uneasy)
	ear.quivering.connect(_on_quivering)
	ear.woken.connect(_on_woken)
	# What happened before a retry has not happened.
	SaveGame.remember(CAUGHT, chapter.has_flag(CAUGHT))


func _wake() -> void:
	# He may have taken up the journey in the middle of the vale.
	var is_inside := chapter.player.global_position.z < way_in.global_position.z - way_in.size.z
	if chapter.has_told(&"watcher_near") or is_inside:
		_begin_to_listen()


func _process(delta: float) -> void:
	if ear.alertness == WatcherEar.Alertness.AWAKE and not _is_over:
		_until_told -= delta
		if _until_told <= 0.0:
			_tell_the_others()
	if is_awake and ear.is_listening:
		_watcher.stir = ear.quiver
		Audio.intensity(ear.quiver)
		_watcher.ear_target = ear.attention


func _on_way_in_reached() -> void:
	_begin_to_listen()
	chapter.aim_for(&"objective.pass_watcher")
	chapter.tell_once(&"watcher_near")


func _begin_to_listen() -> void:
	ear.is_listening = true
	chapter.player.murmurs.enabled = false
	chapter.player.tension.enabled = false
	chapter.play(&"watcher", 6.0)
	Audio.ambience(&"watcher")


# --- The light ---


func _on_stones_loosened() -> void:
	if not ear.is_listening or chapter.has_flag(&"light_passed"):
		return
	for delay: float in [0.0, 0.5, 1.3]:
		await chapter.pause_for(delay)
		Audio.sfx(&"rim_crumbles", slope)
	ear.disturb(_SLIDE, slope.global_position)
	chapter.teach(&"tutorial.watcher")
	await chapter.pause_for(_TURNS_FOR)
	light.pass_over(chapter.player)


func _on_light_passed() -> void:
	chapter.set_flag(&"light_passed")
	if ear.alertness != WatcherEar.Alertness.AWAKE:
		ear.stir = minf(ear.stir, _AFTERWARDS)


# --- The ear ---


func _on_uneasy() -> void:
	Speech.caption(&"caption.ear_stirs", ear)
	chapter.teach(&"tutorial.noise")


func _on_quivering() -> void:
	chapter.set_flag(&"ear_half")
	Events.camera_shaken.emit(0.25, chapter.player.global_position)
	chapter.tell_once(&"ear_stirs")


func _on_woken() -> void:
	chapter.set_flag(CAUGHT)
	SaveGame.remember(CAUGHT, true)
	Speech.stop()
	Speech.caption(&"caption.ear_wakes", ear)
	Events.camera_shaken.emit(0.7, chapter.player.global_position)
	chapter.flare_behind(ear.global_position - chapter.player.global_position)
	chapter.say_once(&"ch2_280")
	_set_alarm(true)
	for index in alarm.get_child_count():
		_bring(alarm.get_child(index) as HoundPack, _COME_FROM[index])


## Puts a pack on the way behind him, near enough to be a chase from the first breath.
func _bring(pack: HoundPack, metres: float) -> void:
	var points := chapter.auto_path.points()
	var he := chapter.player.global_position
	for index in range(chapter.auto_path.next_index(he) - 1, -1, -1):
		var at := points[index].global_position
		if at.distance_to(he) < metres:
			continue
		for hound in pack.hounds:
			at += Vector3(1.8, 0.0, 0.6)
			at.y = chapter.region.height_at(at) + 0.1
			hound.place_at(Transform3D(Basis.looking_at((he - at) * Vector3(1, 0, 1)), at))
		return


## They do not have to find him. The ear knows, and as long as it is awake so do they.
func _tell_the_others() -> void:
	_until_told = _TELLS_EVERY
	for node in alarm.get_children():
		for hound in (node as HoundPack).hounds:
			hound.senses.alert(chapter.player.global_position, 1.0)


func _on_way_out_reached() -> void:
	if _is_over:
		return
	_is_over = true
	ear.is_listening = false
	_watcher.stir = 0.0
	chapter.player.murmurs.enabled = true
	chapter.player.tension.enabled = true
	chapter.play(&"circle", 8.0)
	Audio.ambience(&"dunes", 8.0)
	if chapter.has_flag(CAUGHT):
		for node in alarm.get_children():
			# What it told them to hunt was in the vale.
			(node as HoundPack).shake(2.0)
		await chapter.say_once(&"ch2_290")
	chapter.tell_once(&"watcher_past")


func _set_alarm(on: bool) -> void:
	alarm.visible = on
	alarm.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
