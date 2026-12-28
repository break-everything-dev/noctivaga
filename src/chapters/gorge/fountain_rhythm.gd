class_name FountainRhythm
extends Node3D
## The pulse of the Great Gas Fountain: a breath in, the leap, the flame, the sinking, the dark.
##
## Everything in the gorge follows it: the light, the Humpt Men, the heat on the ledge and the
## music. The flame itself is drawn by [member flame], which only has to have a property
## [code]level[/code] from 0 to 1.

## The flame leaps. From here on it can be crossed.
signal rose
signal sank
## The small flames bow and the air is drawn in: the leap comes in [member intake] seconds.
signal drew_breath

enum Phase { DARK, INTAKE, RISE, HIGH, SINK }

@export var flame: Node3D
@export var glare: Light3D
@export var glare_energy := 26.0
@export var source: LightSource3D
## Metres within which its rising and sinking are captioned.
@export var captioned_within := 230.0
@export_group("Seconds")
@export var dark := 5.0
@export var intake := 1.3
@export var rise := 0.7
@export var high := 7.5
@export var sink := 1.4

## From 0 (out) to 1 (as high as it goes).
var level := 0.0
var phase := Phase.DARK
## How many times it has risen since the chapter began.
var leaps := 0

var _time := 0.0


func _ready() -> void:
	_show()


func _process(delta: float) -> void:
	_time += delta
	if _time >= _length_of(phase):
		_time -= _length_of(phase)
		_next()
	level = _level_now()
	_show()


## Seconds until the flame leaps next, 0 while it stands.
func until_leap() -> float:
	match phase:
		Phase.DARK:
			return dark - _time + intake
		Phase.INTAKE:
			return intake - _time
		Phase.SINK:
			return sink - _time + dark + intake
	return 0.0


## Seconds of light that are left.
func light_left() -> float:
	match phase:
		Phase.RISE:
			return rise - _time + high
		Phase.HIGH:
			return high - _time
	return 0.0


## Starts from the intake, for a scene that wants to see it leap.
func leap_now() -> void:
	phase = Phase.INTAKE
	_time = 0.0
	drew_breath.emit()


func _next() -> void:
	phase = ((phase + 1) % Phase.size()) as Phase
	match phase:
		Phase.INTAKE:
			Audio.sfx(&"fountain_intake", global_position)
			drew_breath.emit()
		Phase.RISE:
			leaps += 1
			Audio.sfx(&"fountain_leap", global_position)
			_caption(&"caption.fountain_rises")
			Events.camera_shaken.emit(0.25, global_position)
			rose.emit()
		Phase.SINK:
			Audio.sfx(&"fountain_sink", global_position)
			_caption(&"caption.fountain_sinks")
			sank.emit()


func _caption(text: StringName) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.global_position.distance_to(global_position) < captioned_within:
		Speech.caption(text, self)


func _level_now() -> float:
	var share := _time / maxf(_length_of(phase), 0.01)
	match phase:
		Phase.INTAKE:
			# It gathers itself: a dim blue bead that shrinks.
			return 0.05 * (1.0 - share)
		Phase.RISE:
			return ease(share, 0.4)
		Phase.HIGH:
			var clock := Time.get_ticks_msec() * 0.001
			var dance := 0.5 + 0.3 * sin(clock * 2.1) + 0.2 * sin(clock * 5.7)
			return 1.0 - 0.14 * dance
		Phase.SINK:
			return 0.9 * (1.0 - smoothstep(0.0, 1.0, share)) + 0.05 * share
	return 0.05


func _length_of(which: Phase) -> float:
	match which:
		Phase.DARK:
			return dark
		Phase.INTAKE:
			return intake
		Phase.RISE:
			return rise
		Phase.HIGH:
			return high
	return sink


func _show() -> void:
	if flame != null:
		flame.set(&"level", level)
	if glare != null:
		glare.light_energy = glare_energy * level
	if source != null:
		source.strength = level
