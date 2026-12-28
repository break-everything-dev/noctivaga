class_name Giant
extends Creature
## A Giant of the Kilns: six metres, slow, and not looking for anybody. He cannot be killed, but
## the Roar makes him reel. Time the crossing, keep out of his sight, stay off his feet.

## Places of his round, in order. Without any he stands at his kiln.
@export var work_places: Array[Marker3D] = []
## Shows the clip with a load between places.
@export var carries := true

var _stoop := 0.0

@onready var fist: Hitbox = %Fist
@onready var _tuning := tuning as GiantTuning
@onready var _head_home := senses.position


func _ready() -> void:
	super()
	(%Steps as CreatureSteps).stepped.connect(_on_stepped)
	stoop(0.0)
	# Gaps that let a man through do not let him through.
	mover.agent.set_navigation_map(NavLayer.giant_map())


## Bends down to look: 0 upright, 1 with his face near the ground. [param sweep] turns his head,
## in radians.
func stoop(amount: float, sweep: float = 0.0) -> void:
	_stoop = amount
	var bent := Vector3(0.0, -_tuning.stoop_drop, -_tuning.stoop_reach) * amount
	senses.position = _head_home + bent
	senses.rotation = Vector3(deg_to_rad(-_tuning.gaze_down) * (1.0 - amount), sweep, 0.0)


## Lowers his eyes to a point. Without this he would lose sight of whatever is at his feet, and
## while he works he does.
func watch(point: Vector3) -> void:
	var drop := senses.global_position.y - point.y
	senses.rotation = Vector3(-atan2(drop, maxf(distance_to(point), 0.5)), 0.0, 0.0)


func is_reeling() -> bool:
	return states.is_in(&"Stagger")


func _on_stepped() -> void:
	Events.camera_shaken.emit(_tuning.step_shake, global_position)


func _on_awareness_changed(state: Senses.Awareness) -> void:
	if states.is_in(&"Work"):
		if state == Senses.Awareness.HUNTING:
			voice(&"giant_notice")
			states.travel(&"Chase")
		elif state != Senses.Awareness.UNAWARE and state != Senses.Awareness.RETURNING:
			states.travel(&"Search")


func _on_struck(info: DamageInfo) -> void:
	if info.source != null:
		senses.alert(info.source.global_position, 1.0)
	if info.kind == &"roar":
		states.travel(&"Stagger")
	else:
		voice(&"giant_annoyed")
