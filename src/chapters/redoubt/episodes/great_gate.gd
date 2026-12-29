extends Episode
## Armour, the Diskos, and the hall of the Great Gate. The whole lower city puts out its lamps so
## that nothing out there may see him leave, and he walks out between two lines of silent men.

const _SALUTE_WITHIN := 6.5
## Seconds the leaves take, as the music for them counts it.
const _OPENING := 21.6
const _WIDE := 1.35
const _FADE := 2.6
const _BEHIND := 1.5
## Nobody hurries here.
const _SOLEMN := 0.5

@export var ride: LiftRide
@export var threshold: Marker3D
@export var rack: Interactable
@export var rack_diskos: Node3D
@export var hall_lights: Array[Node3D] = []
@export var crowd: Multitude
@export var line_of_men: Node3D
@export var master: Extra
@export var warden: Extra
@export var gate: Node3D
@export var gate_bar: CollisionShape3D
## From the back of the hall to the gate.
@export var stations: Array[StoryArea] = []

var _saluted: Dictionary[Extra, bool] = {}


func play() -> void:
	var player := chapter.player
	chapter.voices[&"monstruwacan"] = master
	chapter.voices[&"gate_warden"] = warden
	chapter.play(&"farewell", 3.0)
	if not chapter.has_told(&"armour"):
		await ride.ride()
	player.murmurs.enabled = false
	player.dress(&"wanderer")
	player.place_at(threshold.global_transform)
	Audio.ambience(&"gate_hall", 3.0)
	Game.veil.uncover(1.4)
	await _arm()
	chapter.aim_for(&"objective.walk_out")
	chapter.player.pace = _SOLEMN
	Audio.intensity(0.5)
	await stations[0].until_reached()
	await _lights_out()
	Audio.intensity(1.0)
	_let_the_dark_follow()
	await stations[1].until_reached()
	await chapter.say_once(&"ch1_800")
	await chapter.say_once(&"ch1_810")
	await stations[2].until_reached()
	_open_the_gate()
	await chapter.say_once(&"ch1_820")
	await stations[3].until_reached()
	await chapter.say_once(&"ch1_830")
	await stations[4].until_reached()
	Game.prepare_next()
	await chapter.say_once(&"ch1_850")
	chapter.close_beat(&"great_gate")
	await stations[5].until_reached()
	Game.veil.cover(_FADE)
	await chapter.pause_for(_FADE)


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_awake or line_of_men == null:
		return
	for node in line_of_men.get_children():
		var man := node as Extra
		if man == null or _saluted.has(man):
			continue
		if man.global_position.distance_to(chapter.player.global_position) < _SALUTE_WITHIN:
			_saluted[man] = true
			man.play_animation(&"salute_reversed")
			Audio.sfx(&"armour_move", man)


func _arm() -> void:
	await chapter.pause_for(1.0)
	chapter.say_once(&"ch1_770")
	await (chapter as RedoubtChapter).until_used(rack)
	rack_diskos.visible = false
	chapter.player.arm(true)
	Audio.sfx(&"diskos_wake", chapter.player)
	chapter.player.diskos.spin(true)
	await chapter.pause_for(1.3)
	chapter.player.diskos.spin(false)
	await chapter.say_once(&"ch1_780")
	chapter.close_beat(&"armour")


## One word, and a million lamps obey: first those behind him.
func _lights_out() -> void:
	await chapter.say_once(&"ch1_790")
	create_tween().tween_property(crowd, "lamps", 0.0, 3.0)
	_put_out(hall_lights[0])
	await chapter.pause_for(1.2)


## The others go out one by one as he passes beneath them, so that the darkness walks behind him to
## the door.
func _let_the_dark_follow() -> void:
	for index in range(1, hall_lights.size()):
		var lamp := hall_lights[index]
		while chapter.player.global_position.z > lamp.global_position.z - _BEHIND:
			await chapter.pause_for(0.1)
		_put_out(lamp)


func _put_out(lamp: Node3D) -> void:
	Audio.sfx(&"lights_out", lamp)
	var tween := create_tween().set_parallel()
	for light: Light3D in lamp.find_children("*", "Light3D", true, false):
		tween.tween_property(light, "light_energy", 0.0, 0.45)


func _open_the_gate() -> void:
	Audio.music(&"gate", 1.0)
	Audio.sfx(&"gate_opens", gate)
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(gate.find_child("leaf_l"), "rotation:y", _WIDE, _OPENING)
	tween.tween_property(gate.find_child("leaf_r"), "rotation:y", -_WIDE, _OPENING)
	await chapter.pause_for(_OPENING * 0.45)
	gate_bar.set_deferred(&"disabled", true)
