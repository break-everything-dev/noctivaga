class_name KnockRings
extends Node3D
## Four rings of light that a stone draws in the luminous vapour: heavy, heavy, light, heavy.
##
## What is knocked on the Road can be read here by those who cannot hear it. The last picture of the
## Word in the game, and the only time it is drawn in the world and not in the aether.

const _LIFE := 3.4
const _SHADER := preload("res://src/chapters/last_road/knock_ring.gdshader")

@export var word: WordRhythm
@export var width := 26.0


func knock() -> void:
	var before := 0.0
	for index in word.beats.size():
		var tween := create_tween()
		tween.tween_interval(maxf(word.beats[index] - before, 0.001))
		await tween.finished
		before = word.beats[index]
		Events.aether_beat.emit(global_position, word.weights[index], self)
		_ring(word.weights[index])


func _ring(weight: float) -> void:
	var ring := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * width * lerpf(0.55, 1.0, weight)
	var ink := ShaderMaterial.new()
	ink.shader = _SHADER
	ink.set_shader_parameter(&"weight", weight)
	sheet.material = ink
	ring.mesh = sheet
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var tween := ring.create_tween()
	tween.tween_method(
		func(age: float) -> void: ink.set_shader_parameter(&"age", age), 0.0, 1.0, _LIFE
	)
	tween.tween_callback(ring.queue_free)
