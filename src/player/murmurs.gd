class_name Murmurs
extends Node
## What he mutters by himself: remarks on being hunted, hurt, lost, or simply on the way.
##
## The sets and their moments are listed in docs/STORY.md, section 5. Story lines always come
## first; these fill the silence and never crowd it.

const _BETWEEN := 15.0
const _MOST_DRY_REMARKS := 2
const _IDLE_AFTER := 60.0
const _ASTRAY_AFTER := 120.0
## Metres nearer to the end of the path that count as progress.
const _PROGRESS := 8.0
const _BADLY_HURT := 0.3
const _STONE_SHARE := 0.25
const _MOSS_SHARE := 0.5

static var _times_dry := 0
static var _dry_remarks := 0

## The idle set of this stretch, for example [code]&"idle_dunes"[/code]; empty for none. Chapters
## set it as the land changes.
var idle_set: StringName = &""
## Chapters turn this off where nothing may be said.
var enabled := true

var _since_any := 0.0
var _since_progress := 0.0
var _best_left := INF

@onready var _player := owner as Player


func _ready() -> void:
	Events.player_hurt.connect(_on_player_hurt)
	Events.stone_landed.connect(_on_stone_landed)
	Events.stone_lost.connect(func(_at: Vector3) -> void: _maybe(&"throw_lost"))
	Events.guide_pulsed.connect(_on_guide_pulsed)
	Events.speech_started.connect(func(_line: Dictionary) -> void: _since_any = 0.0)
	await _player.ready
	_player.hunters.hunt_began.connect(func() -> void: _say(&"spotted"))
	_player.hunters.hunt_ended.connect(_on_hunt_ended)
	_player.diskos.ran_dry.connect(_on_diskos_ran_dry)


## The first time it goes out he says nothing: it would sound like a mistake. After that he
## remarks on it twice in the whole journey, and only when it matters.
func _on_diskos_ran_dry() -> void:
	_times_dry += 1
	if _times_dry > 1 and _dry_remarks < _MOST_DRY_REMARKS and _player.hunters.is_any():
		_dry_remarks += 1
		_say(&"light_spent")


func _physics_process(delta: float) -> void:
	_since_any += delta
	_since_progress += delta
	if _player.is_locked() or _player.hunters.is_any():
		_since_progress = 0.0
		return
	_measure_progress()
	if _since_progress >= _ASTRAY_AFTER:
		_since_progress = 0.0
		_say(&"astray_together" if _is_accompanied() else &"astray")
	elif _since_any >= _IDLE_AFTER and _player.locomotion.speed() > 1.0:
		_say(&"idle_homeward" if _is_accompanied() else idle_set)


func _measure_progress() -> void:
	var path := get_tree().get_first_node_in_group(AutoPath.GROUP) as AutoPath
	if path == null:
		_since_progress = 0.0
		return
	var left := path.distance_left(_player.global_position)
	if left < _best_left - _PROGRESS:
		_best_left = left
		_since_progress = 0.0


func _say(set_id: StringName) -> void:
	if enabled and set_id != &"" and _since_any >= _BETWEEN:
		if Speech.bark(set_id, _player):
			_since_any = 0.0


func _maybe(set_id: StringName) -> void:
	if randf() < _STONE_SHARE:
		_say(set_id)


func _is_accompanied() -> bool:
	return get_tree().get_first_node_in_group(Bond.COMPANION_GROUP) != null


func _on_player_hurt(_amount: float, _source: Node) -> void:
	_say(&"hurt_badly" if _player.vigour.ratio() < _BADLY_HURT else &"hurt")


func _on_stone_landed(_at: Vector3, _radius: float) -> void:
	_maybe(&"throw_lands")


## He only speaks of moss where he stands on some.
func _on_hunt_ended() -> void:
	var is_on_moss := _player.footsteps.surface() == &"moss"
	_say(&"lost_them_moss" if is_on_moss and randf() < _MOSS_SHARE else &"lost_them")


func _on_guide_pulsed(_at: Vector3, _direction: Vector3) -> void:
	_say(&"compass")
