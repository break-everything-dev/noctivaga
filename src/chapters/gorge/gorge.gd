extends StoryChapter
## Chapter 4: the Mighty Slope, the gorge of the Gas Fountain, and the sea that left.
##
## The way runs north (-Z). On the Slope there is no light at all, and sound draws the ground; in
## the gorge everything obeys the [FountainRhythm]; on the sea bed there is nothing to be afraid
## of, for once.

## Where the last light goes (z of the Wanderer), and where the blue begins.
const _LIGHT_GOES := Vector2(388.0, 344.0)
const _BLUE_COMES := Vector2(50.0, -8.0)
const _SEA := -262.0
## How dark the gorge is while the flame is down. Never quite black: he has to find his rock.
const _BETWEEN_LEAPS := 0.78
## Seconds between two rings that a creature's own feet draw.
const _FOOTFALL := 0.42

const _GORGE_MOOD := preload("res://data/world/moods/fountain_gorge.tres")
const _SEA_MOOD := preload("res://data/world/moods/dry_sea.tres")

@export var echo: EchoField
@export var rhythm: FountainRhythm
@export var watch: SlopeWatch
## The two that listen where the Slope ends.
@export var listeners: HoundPack
@export var bands: Array[HumptBand] = []
@export var left_hand: Node3D

## How much of the ordinary light is gone, 0 to 1.
var darkness := 0.0

var _sky: NightSky
var _mood_of := &""
var _until_footfall := 0.0


func begin(checkpoint: StringName) -> void:
	_sky = region.get_node(^"NightSky") as NightSky
	super(checkpoint)
	rhythm.rose.connect(func() -> void: set_flag(&"flame_high"))
	rhythm.sank.connect(func() -> void: set_flag(&"flame_high", false))
	Events.stone_landed.connect(_on_stone_landed)
	Events.stone_lost.connect(_on_stone_lost)
	_wire(^"Triggers/Blind", _teach_throwing)
	_wire(^"Triggers/Days", _pass_the_days)
	_wire(^"Triggers/Companion", _walk_with_nobody)
	_wire(^"Triggers/Glow", _see_a_hand)
	_wire(^"Triggers/Overlook", _meet_the_fountain)
	_wire(^"Triggers/FarSide", _look_back)
	_wire(^"Triggers/End", _leave)


func _checkpoint(id: StringName) -> void:
	set_flag(&"flame_high", false)
	player.murmurs.idle_set = &"idle_slope"
	match id:
		&"start", &"brink", &"":
			Audio.music(&"slope")
			Audio.ambience(&"slope_wind")
			if id != &"brink":
				aim_for(&"objective.go_down")
		&"overlook", &"midway", &"far_side":
			player.murmurs.idle_set = &"idle_gorge"
			aim_for(&"objective.cross_gorge")
	_shade(0.0)


func _process(delta: float) -> void:
	if player == null:
		return
	_shade(delta)
	for band in bands:
		band.light_gate = rhythm.level
	watch.is_watching = darkness > 0.7
	_until_footfall -= delta
	if _until_footfall <= 0.0:
		_until_footfall = _FOOTFALL
		_draw_footfalls()


# --- Light ---


## The dark comes and goes with the way, not with time, so that nobody can outrun it.
func _shade(_delta: float) -> void:
	var z := player.global_position.z
	var blue := smoothstep(_BLUE_COMES.x, _BLUE_COMES.y, z)
	darkness = smoothstep(_LIGHT_GOES.x, _LIGHT_GOES.y, z) * (1.0 - blue)
	echo.strength = smoothstep(0.35, 0.95, darkness)
	var gloom := lerpf(_BETWEEN_LEAPS, 0.0, rhythm.level) if z > _SEA else 0.0
	_sky.darkness = darkness if blue <= 0.0 else lerpf(1.0, gloom, blue)
	var mood := &"slope"
	if z < _SEA:
		mood = &"sea"
	elif z < _BLUE_COMES.x:
		mood = &"gorge"
	if mood != _mood_of:
		_change_mood(mood, 0.0 if _mood_of == &"" else 7.0)


func _change_mood(mood: StringName, seconds: float) -> void:
	_mood_of = mood
	match mood:
		&"gorge":
			_sky.blend_to(_GORGE_MOOD, seconds)
			Audio.music(&"gorge", 8.0)
			Audio.ambience(&"gorge")
		&"sea":
			_sky.blend_to(_SEA_MOOD, seconds)
			Audio.music(&"dry_sea", 8.0)
			Audio.ambience(&"dry_sea")


## In the dark whatever walks draws itself.
func _draw_footfalls() -> void:
	if echo.strength <= 0.0:
		return
	for node in get_tree().get_nodes_in_group(Creature.GROUP):
		var creature := node as Creature
		if creature == null or creature.is_dormant() or creature.mover.speed() < 0.4:
			continue
		if creature.distance_to(player.global_position) < 40.0:
			echo.ring(creature.global_position, 2.4, 0.75, 0.55)


# --- The Slope ---


func _teach_throwing() -> void:
	await tell_once(&"blind")
	player.allow(&"throw", true)
	await say_once([&"ch4_060"])
	await until_flag(&"stone_landed")
	await pause_for(1.2)
	await say_once([&"ch4_070"])


func _on_stone_landed(_at: Vector3, _radius: float) -> void:
	set_flag(&"stone_landed")


func _on_stone_lost(_at: Vector3) -> void:
	if darkness > 0.5 and not has_flag(&"stone_lost"):
		set_flag(&"stone_lost")
		tell_once(&"first_pit")


## Three days in half a minute: seen from far above, where he is only the rings of his steps.
func _pass_the_days() -> void:
	if was_heard(&"days"):
		return
	var seq := sequence()
	await seq.veil(true, 0.7)
	player.place_at(_mark(^"Days1").global_transform)
	seq.shot(_shot(^"DaysHigh"), 0.0)
	glide(_shot(^"DaysHigh"), _shot(^"DaysHigher"), 14.0)
	seq.walk(player, _mark(^"Days2"), 1.7)
	await seq.veil(false, 1.2)
	await seq.wait(1.4)
	await seq.say(&"ch4_090")
	await seq.veil(true, 0.9)
	player.place_at(_mark(^"Days3").global_transform)
	seq.shot(_shot(^"DaysNear"), 0.0)
	glide(_shot(^"DaysNear"), _shot(^"DaysNearer"), 12.0)
	seq.play(player, &"sit")
	echo.ring(player.global_position, 5.0, 0.6, 9.0)
	await seq.veil(false, 1.2)
	await seq.wait(0.8)
	await seq.say(&"ch4_100")
	await seq.veil(true, 1.2)
	player.place_at(_mark(^"Days4").global_transform)
	_mark_days_told()
	await seq.finish()
	await Game.veil.uncover(1.0)


func _mark_days_told() -> void:
	_heard[&"days"] = true
	set_flag(told(&"days"))
	Events.beat_started.emit(chapter_id, &"days")
	Events.beat_finished.emit(chapter_id, &"days")


## Nothing is there. He keeps to the right all the same, and now and then he looks.
func _walk_with_nobody() -> void:
	_leave_room(true)
	_glance_left()
	await pause_for(5.0)
	await tell_once(&"companion")


func _glance_left() -> void:
	while darkness > 0.5:
		await pause_for(randf_range(7.0, 13.0))
		player.head_look(left_hand)
		await pause_for(randf_range(1.6, 2.8))
		player.head_look(null)


## Moves the picture so that there is empty space on his left.
func _leave_room(on: bool) -> void:
	var tuning := player.camera.tuning.duplicate() as CameraTuning
	tuning.modes = tuning.modes.duplicate()
	for mode: StringName in [&"explore", &"crouch"]:
		var wide := tuning.modes[mode].duplicate() as CameraMode
		wide.shoulder = -0.95 if on else 0.45
		wide.blend_time = 4.0
		tuning.modes[mode] = wide
	player.camera.tuning = tuning


# --- The gorge ---


func _see_a_hand() -> void:
	_leave_room(false)
	aim_for(&"objective.toward_blue")
	player.murmurs.idle_set = &"idle_gorge"
	await tell_once(&"glow")


## The flame has stood and sunk since before there was anybody. It is shown once from here, whole.
func _meet_the_fountain() -> void:
	aim_for(&"objective.cross_gorge")
	if not was_heard(&"fountain"):
		var seq := sequence()
		seq.walk(player, _mark(^"Overlook"), 1.4)
		seq.shot(_shot(^"FountainDark"), 0.0)
		glide(_shot(^"FountainDark"), _shot(^"FountainHigh"), 17.0)
		await seq.wait(1.6)
		rhythm.leap_now()
		await seq.wait(5.2)
		await seq.tell(&"fountain")
		await seq.finish()
		_heard[&"fountain"] = true
	# He counts the rocks. The flame sinks, and rises.
	var before := rhythm.leaps
	while rhythm.leaps == before:
		await pause_for(0.2)
	await pause_for(1.0)
	await tell_once(&"rocks")


func _look_back() -> void:
	player.head_look(rhythm.glare)
	await tell_once(&"far_side")
	player.head_look(null)


func _leave() -> void:
	Game.prepare_next()
	player.lock(&"leaving")
	player.walk_to(_mark(^"Away").global_position, 2.0)
	await pause_for(1.5)
	finish()


# --- Helpers ---


func _wire(trigger: NodePath, what: Callable) -> void:
	(get_node(trigger) as StoryTrigger).fired.connect(what)


func _mark(marker: NodePath) -> Node3D:
	return $Marks.get_node(marker) as Node3D


func _shot(camera: NodePath) -> Camera3D:
	return $Shots.get_node(camera) as Camera3D
