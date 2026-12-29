class_name PassingLight
extends SpotLight3D
## The light under the crown of the Watcher, when it goes looking. It passes over the vale once,
## and once over him, whoever he is and wherever he stands. It only minds what moves.

## It is on him. While it is, anything that moves is found.
signal arrived
signal passed

const _SECONDS := 9.0
const _WIDTH := 15.0
const _STILL := 0.35
const _GRACE := 0.55

@export var ear: WatcherEar
@export var bright := 900.0

var _is_on_him := false
var _moved_for := 0.0


func _ready() -> void:
	light_energy = 0.0
	visible = false
	set_physics_process(false)


func pass_over(player: Player) -> void:
	visible = true
	set_physics_process(true)
	var middle := player.global_position
	var from := middle + Vector3(-14.0, 0.0, -95.0)
	var to := middle + Vector3(10.0, 0.0, 62.0)
	var tween := create_tween()
	tween.tween_property(self, "light_energy", bright, 1.2)
	tween.parallel().tween_method(
		func(share: float) -> void: _aim(from.lerp(to, share), player), 0.0, 1.0, _SECONDS
	)
	tween.tween_property(self, "light_energy", 0.0, 0.8)
	await tween.finished
	visible = false
	set_physics_process(false)
	passed.emit()


func _aim(at: Vector3, player: Player) -> void:
	look_at(at)
	var is_near := (at - player.global_position).length() < _WIDTH
	if is_near and not _is_on_him:
		arrived.emit()
	_is_on_him = is_near


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if player == null or not _is_on_him:
		return
	var is_moving := player.locomotion.speed() > _STILL or player.diskos.spinning
	_moved_for = _moved_for + delta * Balance.detection_speed() if is_moving else 0.0
	if _moved_for > _GRACE:
		_moved_for = -INF
		# Up through every stage of its waking at once.
		for stage in 3:
			ear.disturb(1.0, player.global_position)
