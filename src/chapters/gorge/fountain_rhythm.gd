class_name FountainRhythm
extends Node3D
## The pulse of the Great Gas Fountain: a breath in, the leap, the flame, the sinking, the dark.
##
## Everything in the gorge follows it: the light, the Humpt Men, the heat on the ledge and the
## music. The flame itself is drawn by [member flame], which has a property [code]level[/code].
##
## One pulse is four bars of the cue [code]gorge[/code]. While that plays, the pulse drifts gently
## onto its beat, so that flame and music are one thing.

## The flame leaps. From here on it can be crossed.
signal rose
signal sank
## The small flames bow and the air is drawn in: the leap comes in [member intake] seconds.
signal drew_breath

enum Phase { DARK, INTAKE, RISE, HIGH, SINK }

## How hard it is pulled towards the music: share of the lag made up each second, and the most
## that its own pace may change.
const _PULL := 0.12
const _MOST_PULL := 0.12

@export var flame: Node3D
@export var source: LightSource3D
@export_group("Seconds")
@export var dark := 3.2
@export var intake := 1.3
@export var rise := 0.7
@export var high := 6.8
@export var sink := 2.4

## Set by the chapter while the cue of the gorge plays.
var follows_music := false
## Set by the chapter while the Slope lies between him and it: nothing of it is heard there.
var is_out_of_hearing := false
## From 0 (out) to 1 (as high as it goes).
var level := 0.0
var phase := Phase.DARK
## How many times it has risen since the chapter began.
var leaps := 0

var _time := 0.0


func _ready() -> void:
	_show()


func _process(delta: float) -> void:
	_time += delta * _pace()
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


## Seconds since the leap, as the music counts them.
func beat() -> float:
	match phase:
		Phase.RISE:
			return _time
		Phase.HIGH:
			return rise + _time
		Phase.SINK:
			return rise + high + _time
		Phase.DARK:
			return rise + high + sink + _time
	return rise + high + sink + dark + _time


func length() -> float:
	return rise + high + sink + dark + intake


## Starts from the intake, for a scene that wants to see it leap.
func leap_now() -> void:
	phase = Phase.INTAKE
	_time = 0.0
	drew_breath.emit()


func _pace() -> float:
	if not follows_music:
		return 1.0
	var lag := fposmod(Audio.music_time(), length()) - beat()
	lag = wrapf(lag, -length() * 0.5, length() * 0.5)
	return 1.0 + clampf(lag * _PULL, -_MOST_PULL, _MOST_PULL)


func _next() -> void:
	phase = ((phase + 1) % Phase.size()) as Phase
	match phase:
		Phase.INTAKE:
			_sound(&"fountain_intake")
			drew_breath.emit()
		Phase.RISE:
			leaps += 1
			_sound(&"fountain_leap")
			Events.camera_shaken.emit(0.25, global_position)
			rose.emit()
		Phase.SINK:
			_sound(&"fountain_sink")
			sank.emit()


func _sound(id: StringName) -> void:
	if not is_out_of_hearing:
		Audio.sfx(id, global_position)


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
	if source != null:
		source.strength = level
