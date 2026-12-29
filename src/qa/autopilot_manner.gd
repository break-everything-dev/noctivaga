class_name AutopilotManner
extends RefCounted
## The kinds of people the autopilot can play as. Games are tested by people who do as they are
## told and then played by people who do not. Chosen with [code]--manner=NAME[/code]:
##
## [codeblock]
## (none)   does what the way asks, defends himself, skips scenes
## runner   sprints everywhere and never waits or hides, until it has cost him his life: then he
##          does as he is told up to the next checkpoint
## gentle   never strikes and never rolls, only walks on
## brawler  goes for every creature he can see, hunting or not
## sleeper  puts the controller down whenever the game asks him for something
## strayer  leaves the way again and again to see what is there
## [/codeblock]

enum Fights { NEVER, WHEN_HUNTED, ALWAYS }

const _NAMES: Array[StringName] = [&"", &"runner", &"gentle", &"brawler", &"sleeper", &"strayer"]
## Seconds the controller lies on the table.
const NAP := 20.0
const _STRAY_EVERY := 25.0
const _STRAY_FOR := 10.0

var name: StringName = &""
var hurries := false
var fights := Fights.WHEN_HUNTED

var _nap_left := 0.0
var _walked := 0.0
var _side := 1.0


func _init(wanted: StringName) -> void:
	if wanted not in _NAMES:
		push_error("No such manner: %s" % wanted)
		return
	name = wanted
	hurries = wanted == &"runner"
	if wanted == &"gentle":
		fights = Fights.NEVER
	elif wanted == &"brawler":
		fights = Fights.ALWAYS


## He was destroyed. Even a runner thinks about that for a while.
func learn() -> void:
	hurries = false


## A new checkpoint, and good resolutions are forgotten.
func forget() -> void:
	hurries = name == &"runner"


## The game asked for something. Returns true if this person lets it pass for now.
func is_asked() -> bool:
	if name == &"sleeper" and _nap_left <= 0.0:
		_nap_left = NAP
	return name == &"sleeper"


## True while the controller lies on the table.
func is_asleep(delta: float) -> bool:
	_nap_left -= delta
	return _nap_left > 0.0


## Turns the way into the direction this person really takes, or leaves it alone.
func bend(direction: Vector3, delta: float) -> Vector3:
	if name != &"strayer":
		return direction
	_walked += delta
	if _walked < _STRAY_EVERY:
		return direction
	if _walked > _STRAY_EVERY + _STRAY_FOR:
		_walked = 0.0
		_side = -_side
	return direction.rotated(Vector3.UP, _side * PI * 0.5)
