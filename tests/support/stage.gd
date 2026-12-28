class_name TestStage
extends Node3D
## A bare floor with the player on it and a pair of hands, for tests that measure how it plays.

const TICK := 1.0 / 60.0

var player: Player
var hands := AutopilotHands.new()


func _init(floor_basis: Basis = Basis.IDENTITY) -> void:
	add_child(block(Vector3(200.0, 1.0, 200.0), floor_basis * Vector3(0.0, -0.5, 0.0), floor_basis))
	player = Chapter.PLAYER.instantiate()
	add_child(player)


func _exit_tree() -> void:
	hands.let_go()


## A solid box of the world.
static func block(size: Vector3, at: Vector3, turn: Basis = Basis.IDENTITY) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	body.transform = Transform3D(turn, at)
	body.collision_layer = Layers.WORLD
	return body


## Lets time pass and calls [param each] after every physics tick with the seconds so far.
func run(seconds: float, each: Callable = Callable()) -> void:
	for tick in roundi(seconds / TICK):
		await get_tree().physics_frame
		if each.is_valid():
			each.call((tick + 1) * TICK)


## Seconds until [param condition] holds, or -1 if it does not within [param limit].
func time_until(condition: Callable, limit: float = 5.0) -> float:
	var passed := 0.0
	while passed < limit:
		await get_tree().physics_frame
		passed += TICK
		if condition.call():
			return passed
	return -1.0
