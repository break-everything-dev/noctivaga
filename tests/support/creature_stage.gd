class_name CreatureStage
extends TestStage
## The test floor with creatures on it, and a clerk who writes down what they do.

const HOUND := "res://src/creatures/night_hound/night_hound.tscn"

## Seconds since the stage was set.
var clock := 0.0
## One entry for each announced attack: who, when, and when it said it would land.
var tells: Array[Dictionary] = []
## One entry for each blow that reached the player: from whom and when.
var hits: Array[Dictionary] = []


func _enter_tree() -> void:
	Events.attack_telegraphed.connect(_on_attack_telegraphed)
	Events.player_hurt.connect(_on_player_hurt)
	LightField.ambient = 0.0
	LightField.clear_cache()


func _exit_tree() -> void:
	super()
	Events.attack_telegraphed.disconnect(_on_attack_telegraphed)
	Events.player_hurt.disconnect(_on_player_hurt)


func _physics_process(delta: float) -> void:
	clock += delta


## Puts a scene on the floor, facing [param degrees] (0 is -Z).
func put(path: String, at: Vector3, degrees: float = 0.0) -> Node3D:
	var node: Node3D = (load(path) as PackedScene).instantiate()
	node.position = at
	node.rotation_degrees.y = degrees
	add_child(node)
	return node


func pack(size: int, at: Vector3) -> HoundPack:
	var hounds := HoundPack.new()
	hounds.size = size
	hounds.position = at
	add_child(hounds)
	return hounds


## Tells a pack where the player is, as a howl would.
func rouse(hounds: HoundPack) -> void:
	for hound in hounds.hounds:
		hound.senses.alert(player.global_position, 1.0)


## A light that creatures see by, drawn or not.
func lamp(at: Vector3, radius: float, shelters: bool = false) -> LightSource3D:
	var light := LightSource3D.new()
	light.position = at
	light.radius = radius
	light.shelters = shelters
	add_child(light)
	return light


## Stops the player from dying, so that a fight can be watched for long.
func keep_player_alive() -> void:
	player.vigour.damaged.connect(func(_info: DamageInfo) -> void: player.vigour.restore())


func _on_attack_telegraphed(creature: Node3D, seconds: float) -> void:
	tells.append({"who": creature, "at": clock, "lands_at": clock + seconds})


func _on_player_hurt(_amount: float, source: Node) -> void:
	hits.append({"who": source, "at": clock})
