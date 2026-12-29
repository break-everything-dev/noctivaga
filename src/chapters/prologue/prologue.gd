extends StagedChapter
## The Days of Light: the only sun in the game, a gate that sticks, and a woman who does not turn.
## He sees no more of her face than its edge. That she turns round is kept for the last scene.
##
## The sun ages with his steps and never grows younger. It follows the farthest he has come, so
## turning back changes nothing; and if he stands still it goes on a little by itself, because
## evenings do. It cannot go out without him: the last of it takes his last steps.

## Metres walked along the path, and how old the sun is there.
@export var course: Curve
## How far the sun may run ahead of somebody who only stands and looks, and how fast.
@export var idle_lead := 0.09
@export var idle_pace := 0.0035
## Metres at which she goes ahead of him beyond the gate, and her pace.
@export var ahead := 4.6
@export var her_pace := 1.75
## Metres to the right of the path at which she goes, so that he does not hide her.
@export var beside := 1.0
## Seconds without a step after which he is told how to walk.
@export var patience := 4.0

@export var meadow: Meadow
@export var mirdath: Extra
@export var gate: MeadowGate
@export var path: Path3D
@export var star: MeshInstance3D
@export var look_up: Camera3D

## Metres along the path of the moments that are told there.
@export_group("Moments")
@export var late_at := 104.0
@export var hum_at := 118.0
@export var gate_at := 134.0
@export var red_at := 158.0
@export var question_at := 176.0
@export var out_at := 205.0
@export var light_at := 226.0

var _farthest := 0.0
var _lead := 0.0
var _length := 0.0
var _her_place := 0.0
var _is_ending := false
var _is_gone := false
## How far the dusk has taken her: 0 not at all, 1 altogether.
var _dusk := 0.0
var _stood := 0.0
var _his_eyes := Marker3D.new()


func begin(checkpoint: StringName) -> void:
	super(checkpoint)
	LightField.ambient = 1.0
	player.arm(false)
	player.dress(&"wanderer_plain")
	player.pace = 0.58
	player.murmurs.enabled = false
	player.tension.enabled = false
	for action: StringName in [&"sprint", &"crouch", &"dodge", &"throw", &"listen", &"guide"]:
		player.allow(action, false)
	voices[&"mirdath"] = mirdath
	_his_eyes.position.y = 1.7
	player.add_child(_his_eyes)
	Events.speech_started.connect(_on_speech_started)
	_length = path.curve.get_baked_length()
	_her_place = path.curve.get_closest_offset(path.to_local(mirdath.global_position))
	gate.opened.connect(_on_gate_opened)
	Audio.ambience(&"meadow", 2.0)
	Audio.intensity(0.0)
	Audio.music(&"prologue", 3.0, mirdath)
	aim_for(&"objective.days_of_light")
	await pause_for(2.0)
	tell_once(&"sunlight")


func _physics_process(delta: float) -> void:
	if player == null or _is_ending:
		return
	var here := path.curve.get_closest_offset(path.to_local(player.global_position))
	var before := _farthest
	# Nobody can skip ahead by cutting across: the path only counts from where he has been.
	_farthest = maxf(_farthest, minf(here, _farthest + 1.0))
	if _farthest > before:
		_lead = maxf(_lead - (_farthest - before) * 0.004, 0.0)
	else:
		_lead = minf(_lead + idle_pace * delta, idle_lead)
	var age := maxf(meadow.age, course.sample_baked(_farthest) + _lead * _patience())
	meadow.age = move_toward(meadow.age, age, delta * 0.12)
	Audio.intensity(meadow.age)
	LightField.ambient = 1.0 - smoothstep(0.55, 0.95, meadow.age)
	_help_him_walk(delta)
	_tell_what_is_due()
	_lead_the_way(delta)


## Standing about ages the evening, but never brings on the next moment by itself.
func _patience() -> float:
	return 1.0 if _farthest < out_at else 0.0


func _tell_what_is_due() -> void:
	if _farthest > late_at:
		tell_once(&"late")
	if _farthest > hum_at:
		tell_once(&"hum")
	if _farthest > gate_at:
		tell_once(&"gate")
	if gate.is_open and _farthest > red_at:
		tell_once(&"red")
	if gate.is_open and _farthest > question_at:
		tell_once(&"question")
	if _farthest > out_at and not _is_gone:
		_is_gone = true
		_let_her_go()
	if _farthest > light_at:
		_is_ending = true
		_end()


## Only somebody who stands there and does not know how is told, and nobody twice.
func _help_him_walk(delta: float) -> void:
	if has_told(&"tutorial.walk") or Game.veil.is_covered():
		return
	if player.velocity.length() > 0.2:
		mark_told(&"tutorial.walk")
	_stood += delta
	if _stood > patience:
		teach(&"tutorial.walk")


## Beyond the gate she goes before him, and she does not look round. In the last dusk she draws
## away from him.
func _lead_the_way(delta: float) -> void:
	if not gate.is_open or not mirdath.visible:
		return
	var wanted := minf(_farthest + ahead + _dusk * 7.0, _length)
	if _her_place >= wanted:
		mirdath.play_animation(&"idle_hum")
		return
	_her_place = minf(_her_place + (her_pace + _dusk * 0.9) * delta, wanted)
	var line := path.curve.sample_baked_with_rotation(_her_place)
	var aside := smoothstep(0.0, 8.0, _her_place - gate_at - 9.0) * (beside + _dusk * 1.5)
	var spot := path.to_global(line.origin + line.basis.x * aside)
	var way := (spot - mirdath.global_position) * Vector3(1.0, 0.0, 1.0)
	mirdath.play_animation(&"walk")
	mirdath.global_position = Vector3(spot.x, region.height_at(spot), spot.z)
	if way.length() > 0.001:
		var heading := atan2(-way.x, -way.z)
		mirdath.rotation.y = lerp_angle(mirdath.rotation.y, heading, 1.0 - exp(-delta * 4.0))


## "Say it properly." For once she looks over her shoulder, as far as a neck goes.
func _on_speech_started(line: Dictionary) -> void:
	if line["id"] == &"ch0_100":
		mirdath.look_at_somebody(_his_eyes)


func _on_gate_opened() -> void:
	tell_once(&"gate")
	aim_for(&"")


## The light goes from her as it goes from everything. When it is dark there is nobody there.
func _let_her_go() -> void:
	Audio.ambience(&"slope_wind", 7.0)
	Speech.caption(&"caption.hum_fades", mirdath)
	mirdath.look_at_somebody(null)
	var fading := create_tween()
	fading.tween_method(_take_her, 0.0, 1.0, 3.6)
	await fading.finished
	mirdath.visible = false
	create_tween().tween_property(meadow, ^"gloom", 1.0, 9.0)
	await tell_once(&"out")


func _take_her(share: float) -> void:
	_dusk = share
	for mesh: GeometryInstance3D in mirdath.find_children("*", "GeometryInstance3D", true, false):
		mesh.transparency = smoothstep(0.25, 1.0, share)


## Still walking, in the dark, when a long way up somebody has left a light on.
func _end() -> void:
	await until_told(&"out")
	await pause_for(1.2)
	Audio.music(&"", 5.0)
	var seq := sequence(true, false)
	_aim_at_the_light()
	seq.walk(player, mark("LastSteps"), 1.5)
	seq.shot(look_up, 60.0, 4.0)
	Game.prepare_next()
	await seq.wait(4.6)
	_light_the_lamp()
	await seq.wait(2.2)
	if not seq.skipped:
		await tell_once(&"light")
	Audio.sfx(&"title_struck")
	Events.wordmark_requested.emit(6.0)
	await seq.wait(6.5)
	await seq.veil(true, 1.6)
	finish()


## The lamp has to stand where it stands on the title screen, over the name.
func _aim_at_the_light() -> void:
	var way := star.global_position - look_up.global_position
	var above := (0.5 - TitleBackdrop.LIGHT_AT) * 2.0 * tan(deg_to_rad(look_up.fov) / 2.0)
	var pitch := atan2(way.y, Vector2(way.x, way.z).length()) - atan(above)
	look_up.global_rotation = Vector3(pitch, atan2(-way.x, -way.z), 0.0)


## Somebody turns a switch: it catches, falters, and burns.
func _light_the_lamp() -> void:
	star.visible = true
	Audio.sfx(&"light_on")
	var lamp := (star.mesh as QuadMesh).material as ShaderMaterial
	var glow := func(strength: float) -> void: lamp.set_shader_parameter(&"strength", strength)
	var tween := create_tween()
	tween.tween_method(glow, 0.0, 1.3, 0.07)
	tween.tween_method(glow, 0.25, 0.25, 0.09)
	tween.tween_method(glow, 0.25, 1.4, 0.25)
	tween.tween_method(glow, 1.4, 1.0, 1.6)


## Returns when a beat has been told to its end.
func until_told(beat: StringName) -> void:
	while not has_told(beat) or Speech.is_speaking():
		await pause_for(0.2)
