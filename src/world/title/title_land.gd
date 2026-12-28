class_name TitleLand
extends Node3D
## The Land behind the title: one fire near by, and very far off the Redoubt with its star.
##
## The title screen draws its lettering round this picture, so the Final Light has to stand at
## half the width and [member light_at] of the height of any window, and the horizon at
## [member horizon_at]. The camera and the distance of the Redoubt are worked out from that.

@export var light_at := 0.115
@export var horizon_at := 0.745
@export var fov := 45.0

@onready var _camera: Camera3D = $Camera
@onready var _redoubt: GreatRedoubt = $GreatRedoubt


func _ready() -> void:
	_camera.fov = fov
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	var half := tan(deg_to_rad(fov) * 0.5)
	var pitch := atan((horizon_at - 0.5) * 2.0 * half)
	_camera.rotation = Vector3(pitch, 0.0, 0.0)
	var elevation := pitch + atan((0.5 - light_at) * 2.0 * half)
	var star := (_redoubt.get_node(^"FinalLight") as Node3D).position.y
	var eye := _camera.global_position
	_redoubt.global_position = Vector3(eye.x, eye.y - 3.0, eye.z - (star - 3.0) / tan(elevation))
	_camera.make_current()


## The Word is beaten: every window answers. Called by the title screen.
func beat(weight: float) -> void:
	_redoubt.pulse(weight * 0.8, 0.7)
