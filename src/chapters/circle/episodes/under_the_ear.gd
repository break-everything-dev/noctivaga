extends Episode
## The vale beneath the Watcher of the North-East. The enemy is his own noise.
##
## Ash winds through the scree: long and quiet, or straight and loud. Moss is for standing still
## in. Halfway, one Humpt Man is busy with some bones, right on the quiet way: go round over the
## stones, wait for him to shift, or send him off with a stone. If the ear wakes, the Land comes,
## and there is only running.

const CAUGHT := &"caught_by_ear"
## How far that stirs it: enough to quiver, with room for somebody who stands still.
const _SLIDE := 0.64

@export var ear: WatcherEar
@export var way_in: StoryArea
@export var way_out: StoryArea
@export var gnawer: HumptMan
## Where some of the hillside comes down by itself, so that even the quietest see the ear move.
@export var loose_stones: StoryArea
@export var slope: Node3D
## Hounds that come when the ear wakes, and only then.
@export var alarm: Node3D

var _is_over := false
## The beast itself, which stands in the region and shows what the ear hears.
var _watcher: Watcher


func _prepare() -> void:
	_watcher = chapter.region.get_node(^"SetPieces/watcher_ne") as Watcher
	_set_alarm(false)
	ear.is_listening = false
	way_in.reached.connect(_on_way_in_reached)
	way_out.reached.connect(_on_way_out_reached)
	loose_stones.reached.connect(_on_stones_loosened)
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


func _process(_delta: float) -> void:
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


func _on_uneasy() -> void:
	Speech.caption(&"caption.ear_stirs", ear)
	chapter.teach(&"tutorial.noise")


func _on_quivering() -> void:
	chapter.set_flag(&"ear_half")
	Events.camera_shaken.emit(0.25, chapter.player.global_position)
	chapter.tell_once(&"ear_stirs")


func _on_stones_loosened() -> void:
	if not ear.is_listening:
		return
	for delay: float in [0.0, 0.5, 1.3]:
		await chapter.pause_for(delay)
		Audio.sfx(&"rim_crumbles", slope)
	if ear.stir < _SLIDE:
		ear.disturb(_SLIDE, slope.global_position)


func _on_woken() -> void:
	chapter.set_flag(CAUGHT)
	SaveGame.remember(CAUGHT, true)
	Speech.stop()
	Speech.caption(&"caption.ear_wakes", ear)
	Events.camera_shaken.emit(0.7, chapter.player.global_position)
	chapter.flare_behind(ear.global_position - chapter.player.global_position)
	chapter.say_once(&"ch2_280")
	if is_instance_valid(gnawer):
		gnawer.leave()
	_set_alarm(true)
	for node in alarm.get_children():
		var pack := node as HoundPack
		for hound in pack.hounds:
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
	for node in alarm.get_children():
		# What it told them to hunt was in the vale.
		(node as HoundPack).shake(2.0)
	if chapter.has_flag(CAUGHT):
		await chapter.say_once(&"ch2_290")
	chapter.tell_once(&"watcher_past")


func _set_alarm(on: bool) -> void:
	alarm.visible = on
	alarm.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
