class_name CameraMode
extends Resource
## How the camera holds itself in one situation. Saved under data/tuning/camera/.

## Metres behind the shoulder.
@export var distance := 3.4
## Metres above the feet that the camera turns around.
@export var height := 1.55
## Metres to the right of the body.
@export var shoulder := 0.45
## Degrees added to the player's field of view.
@export var fov_offset := 0.0
## Seconds to settle into this mode.
@export var blend_time := 0.5
## Multiplies the look speed, lower for careful aiming.
@export var look_factor := 1.0
