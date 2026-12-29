class_name BlackBelow
extends MeshInstance3D
## What lies beyond the rim of the Slope: nothing at all. A sheet of black that stands a little
## below his feet, so that the ground ends wherever it falls away, and goes down with him until the
## dark has closed over everything and he needs no rim any more.
##
## The last small light behind him is given back along that rim, for as long as he sees it.

## Height of the rim as it is seen from the end of the Road.
@export var highest := -2.4
## Metres that it keeps below his feet once he goes over.
@export var below_feet := 1.7
## The light that is mirrored.
@export var lamp: Node3D

## From 0 (gone) to 1. The chapter takes it away as the light goes.
var strength := 1.0

var _player: Player
var _material: ShaderMaterial


func _ready() -> void:
	_material = material_override as ShaderMaterial
	_material.set_shader_parameter(&"lamp", lamp.global_position)
	Events.player_ready.connect(func(who: Node3D) -> void: _player = who as Player)


func _process(delta: float) -> void:
	visible = strength > 0.0
	if not visible or _player == null:
		return
	var level := minf(highest, _player.global_position.y - below_feet)
	global_position.y = lerpf(global_position.y, level, 1.0 - exp(-3.0 * delta))
	_material.set_shader_parameter(&"strength", strength)
