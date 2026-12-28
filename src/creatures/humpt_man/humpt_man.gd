class_name HumptMan
extends Creature
## A Humpt Man: stooped, strong, half human, curious and cruel. He hates the light and hates to be
## looked at. The [HumptBand] decides who throws, who rushes and who fetches the wounded.

const FEARS_LIGHT := &"fears_light"

var band: HumptBand
## The one who drags him away, or null.
var bearer: HumptMan

@onready var fist: Hitbox = %Fist
@onready var _tuning := tuning as HumptTuning


func _ready() -> void:
	super()
	add_to_group(FEARS_LIGHT)
	if band == null:
		_join_band.call_deferred()


func think(passed: float) -> void:
	var is_bound := states.is_in(&"Dead") or states.is_in(&"Down") or states.is_in(&"Act")
	if not is_bound and band != null and band.must_be_still() and not states.is_in(&"Still"):
		states.travel(&"Still")
		return
	super(passed)


## How bright it is where he stands.
func dazzle() -> float:
	return LightField.exposure_at(global_position + Vector3.UP * 1.1)


## True while the player could be looking at him.
func is_watched() -> bool:
	var player := wanderer()
	# In the gorge the dark is complete whenever they move at all.
	if player == null or (band != null and band.is_gated):
		return false
	var is_dark := dazzle() < _tuning.shuns_light * 0.5
	var reach := _tuning.watched_in_dark if is_dark else _tuning.watched_range
	if distance_to(player.global_position) > reach:
		return false
	return PlayerView.sees(self, _tuning.watched_angle)


## Whether the band may give him something to do.
func is_free() -> bool:
	return states.is_in(&"Stalk")


func throw_at(prey: Node3D) -> void:
	states.travel(&"Throw", {"prey": prey})


func rush(prey: Node3D) -> void:
	states.travel(&"Rush", {"prey": prey})


## Fetches a fallen companion.
func fetch(friend: HumptMan) -> void:
	states.travel(&"Drag", {"friend": friend})


func leave() -> void:
	if is_alive():
		states.travel(&"Leave")


## Where a stone leaves his hand.
func hand() -> Vector3:
	return animator.bone_at("hand_r", global_transform * Vector3(0.45, 1.9, -0.3))


func _join_band() -> void:
	var parent := get_parent()
	if parent is HumptBand:
		(parent as HumptBand).adopt(self)
		return
	var own := HumptBand.new()
	own.size = 0
	own.tuning = _tuning
	own.position = position
	parent.add_child(own)
	own.adopt(self)


func _on_awareness_changed(state: Senses.Awareness) -> void:
	if not is_alive() or (band != null and band.must_be_still()):
		return
	var is_idle := states.is_in(&"Loiter") or states.is_in(&"Seek")
	if state == Senses.Awareness.HUNTING and is_idle:
		voice(&"humpt_grunt")
		states.travel(&"Stalk")
	elif states.is_in(&"Loiter") and state != Senses.Awareness.UNAWARE:
		states.travel(&"Seek")


func _on_struck(info: DamageInfo) -> void:
	if info.source != null:
		senses.alert(info.source.global_position, 1.0)
	if health.current > info.amount:
		voice(&"humpt_hurt")
		states.travel(&"Reel", {"info": info})


func _on_depleted(info: DamageInfo) -> void:
	states.travel(&"Down", {"info": info})
	super(info)
