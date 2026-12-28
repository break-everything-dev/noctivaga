class_name NightHound
extends Creature
## A Night-Hound: the size of a small horse, and never alone for long.
##
## By itself it roams, tracks and bites. Whom to hunt, where to stand and whose turn it is are
## decided by its [HoundPack].

## The pack it belongs to. A hound without one founds its own.
var pack: HoundPack
var trail := ScentTrail.new()

@onready var jaws: Hitbox = %Jaws
@onready var _tuning := tuning as HoundTuning


func _ready() -> void:
	super()
	trail.memory = _tuning.memory
	senses.heard.connect(_on_heard)
	if pack == null:
		_join_pack.call_deferred()


func _physics_process(delta: float) -> void:
	trail.advance(delta)
	super(delta)


func think(passed: float) -> void:
	if senses.is_target_visible:
		trail.note(senses.last_known)
	super(passed)


## Whether it can be told to do something else right now.
func is_free() -> bool:
	return states.is_in(&"Hunt")


## The pack gives it the turn to attack.
func attack(prey: Node3D) -> void:
	states.travel(&"Lunge", {"prey": prey})


func run_away() -> void:
	if is_alive() and not states.is_in(&"Flee"):
		states.travel(&"Flee")


func _join_pack() -> void:
	var parent := get_parent()
	if parent is HoundPack:
		(parent as HoundPack).adopt(self)
		return
	var own := HoundPack.new()
	own.size = 0
	own.tuning = _tuning
	own.position = position
	parent.add_child(own)
	own.adopt(self)


func _on_heard(at: Vector3, _strength: float) -> void:
	trail.note(at)


func _on_awareness_changed(state: Senses.Awareness) -> void:
	if not is_alive():
		return
	if state == Senses.Awareness.HUNTING:
		if states.is_in(&"Roam") or states.is_in(&"Track"):
			states.travel(&"Howl" if pack != null and pack.may_howl() else &"Hunt")
	elif state == Senses.Awareness.UNEASY or state == Senses.Awareness.SEEKING:
		if states.is_in(&"Roam"):
			states.travel(&"Track")


func _on_struck(info: DamageInfo) -> void:
	# A blow tells it exactly where its enemy is.
	if info.source != null:
		senses.alert(info.source.global_position, 1.0)
	if info.kind == &"roar" and pack != null:
		pack.shake(_tuning.roar_fear / maxf(pack.living(), 1.0))
	if health.current > info.amount:
		voice(&"hound_hurt")
		states.travel(&"Reel", {"info": info})


func _on_depleted(info: DamageInfo) -> void:
	states.travel(&"Dead", {"info": info})
	super(info)
