class_name Conduit
extends Node3D
## The broken pipe that still holds a little of the Earth-Current. The spinning Diskos wakes it.

signal woken

@export var arcs: MeshInstance3D
@export var glow: Light3D
@export var reach := 4.2
## Seconds of spinning beside it.
@export var patience := 1.5

var player: Player
var is_awake := false

## How near it is to waking, 0 to 1.
var _charge := 0.0


func _ready() -> void:
	Events.player_ready.connect(func(who: Node3D) -> void: player = who as Player)
	_show(0.0)


func _physics_process(delta: float) -> void:
	if player == null or is_awake:
		return
	var is_near := player.global_position.distance_to(global_position) < reach
	var is_fed := is_near and player.diskos.spinning
	var before := _charge
	_charge = clampf(_charge + (delta if is_fed else -delta) / patience, 0.0, 1.0)
	if before == 0.0 and _charge > 0.0:
		Audio.sfx(&"current_stirs", self)
	_show(_charge * 0.6)
	if _charge >= 1.0:
		is_awake = true
		_show(1.0)
		woken.emit()


func _show(amount: float) -> void:
	(arcs.material_override as ShaderMaterial).set_shader_parameter(&"lit", amount)
	glow.light_energy = amount * 5.0
