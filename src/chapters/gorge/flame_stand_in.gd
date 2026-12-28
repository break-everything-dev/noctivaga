extends Node3D
## Stands in for the flame until the real one is there: three nested cones that follow [member level].

var level := 0.0:
	set(value):
		level = value
		visible = level > 0.02
		scale = Vector3(0.6 + 0.4 * level, maxf(level, 0.02), 0.6 + 0.4 * level)
