class_name SparringFoe
extends CharacterBody3D
## The smallest creature that keeps the rules of the Land: it senses, hunts, announces its blow,
## lunges, reels and falls. For trying out combat, and a pattern for real creatures (which use
## [StateMachine] once they have more to do than this).

enum Phase { REST, CHASE, TELL, LUNGE, RECOVER, REEL, DOWN }

const _SPEED := 4.6
const _STRIKE_FROM := 3.4
const _TELL := 0.6
const _LUNGE_TIME := 0.35
const _LUNGE_SPEED := 10.0
const _RECOVERY := 0.9
const _DAMAGE := 18.0
const _GRAVITY := 22.0

var _phase := Phase.REST
var _left := 0.0
var _heading := Vector3.ZERO

@onready var _senses: Senses = $Senses
@onready var _health: Health = $Health
@onready var _jaws: Hitbox = $Jaws
@onready var _body: Node3D = $Body


func _ready() -> void:
	add_to_group(&"creature")
	_health.damaged.connect(_on_damaged)
	_health.depleted.connect(_on_depleted)


func _physics_process(delta: float) -> void:
	_left -= delta
	match _phase:
		Phase.REST:
			_move(Vector3.ZERO, delta)
			if _senses.state == Senses.Awareness.HUNTING:
				_enter(Phase.CHASE)
		Phase.CHASE:
			_chase(delta)
		Phase.TELL:
			_heading = _to_target().normalized()
			_move(Vector3.ZERO, delta)
			if _left <= 0.0:
				_jaws.activate(DamageInfo.create(_DAMAGE, &"hound", self, 0.4))
				_enter(Phase.LUNGE, _LUNGE_TIME)
		Phase.LUNGE:
			_move(_heading * _LUNGE_SPEED, delta)
			if _left <= 0.0:
				_jaws.deactivate()
				_enter(Phase.RECOVER, _RECOVERY)
		Phase.RECOVER, Phase.REEL:
			_move(Vector3.ZERO, delta)
			if _left <= 0.0:
				_enter(Phase.CHASE)


func _chase(delta: float) -> void:
	if _senses.state != Senses.Awareness.HUNTING:
		_enter(Phase.REST)
		return
	var offset := _to_target()
	_heading = offset.normalized()
	_move(_heading * _SPEED, delta)
	if offset.length() < _STRIKE_FROM:
		var seconds := _TELL * Balance.tell_time()
		Events.attack_telegraphed.emit(self, seconds)
		_enter(Phase.TELL, seconds)


func _move(flat: Vector3, delta: float) -> void:
	velocity = Vector3(flat.x, velocity.y - _GRAVITY * delta, flat.z)
	move_and_slide()
	if _heading != Vector3.ZERO:
		rotation.y = lerp_angle(rotation.y, atan2(-_heading.x, -_heading.z), 12.0 * delta)


func _to_target() -> Vector3:
	return (_senses.last_known - global_position) * Vector3(1.0, 0.0, 1.0)


func _enter(phase: Phase, seconds: float = 0.0) -> void:
	_phase = phase
	_left = seconds
	# Crouching low is the picture of the tell.
	_body.scale.y = 0.6 if phase == Phase.TELL else 1.0


func _on_damaged(info: DamageInfo) -> void:
	if not _health.is_depleted():
		_jaws.deactivate()
		_senses.alert(global_position + info.direction * -2.0, 1.0)
		_enter(Phase.REEL, info.stagger)


func _on_depleted(_info: DamageInfo) -> void:
	_enter(Phase.DOWN)
	_senses.forget()
	_jaws.deactivate()
	collision_layer = 0
	var tween := create_tween()
	tween.tween_property(_body, "scale", Vector3(1.2, 0.1, 1.2), 0.3)
	tween.tween_interval(2.0)
	tween.tween_callback(queue_free)
