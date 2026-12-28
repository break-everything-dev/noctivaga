class_name Statue
extends Node3D
## A man in broken armour carrying a woman, cut in stone. Nobody knows how old it is.
##
## Made from the models of the two themselves, holding still.

const _BODIES: Dictionary[String, StringName] = {
	"res://assets/models/wanderer/wanderer.glb": &"carry_idle",
	"res://assets/models/naani/naani.glb": &"carried",
}
## Where his arms hold her, as in player.tscn: across him, her head at his left shoulder.
const _ARMS := Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(0.0, 1.05, -0.38))

@export var stone: Material


func _ready() -> void:
	var is_first := true
	for path in _BODIES:
		if not ResourceLoader.exists(path):
			continue
		var body: Node3D = (load(path) as PackedScene).instantiate()
		var about := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		body.transform = about if is_first else _ARMS * about
		is_first = false
		add_child(body)
		_turn_to_stone(body, _BODIES[path])


func _turn_to_stone(body: Node3D, pose: StringName) -> void:
	for node in body.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = stone
	for node in body.find_children("*", "AnimationPlayer", true, false):
		var clips := node as AnimationPlayer
		if clips.has_animation(pose):
			clips.play(pose)
			clips.advance(0.4)
			clips.pause()
