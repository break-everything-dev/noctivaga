extends Chapter
## A place to meet every creature one at a time. Not part of the journey: start it with
## [code]--chapter=zoo[/code] and choose a pen with [code]--checkpoint=<pen>[/code].
##
## Each pen is a script in the pens folder that sets the stage for one behaviour. Only the chosen
## pen is built, so that nothing in the next one can hear what happens here. The gate at the far
## end leads to the next.

const _PENS := "res://src/chapters/zoo/pens/%s_pen.gd"
const _GATE_AT := Vector3(0.0, 1.0, -44.0)

## In the order of the gates.
@export var pens: Array[StringName] = []

var pen: ZooPen


func begin(checkpoint: StringName) -> void:
	for id in pens:
		var start := Checkpoint.new()
		start.id = id
		start.position = Vector3(0.0, 0.3, 24.0)
		add_child(start)
	super(checkpoint)


func _checkpoint(id: StringName) -> void:
	pen = (load(_PENS % id) as GDScript).new()
	pen.name = "Pen"
	pen.player = player
	add_child(pen)
	pen.bake()
	_place_gate(id)


func _place_gate(id: StringName) -> void:
	var gate := Interactable.new()
	gate.prompt_id = &"prompt.finish"
	gate.position = pen.ground_at(_GATE_AT) + Vector3.UP
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	(shape.shape as SphereShape3D).radius = 1.5
	gate.add_child(shape)
	pen.add_child(gate)
	pen.lamp(gate.position + Vector3.UP * 2.0, 6.0, Color(0.6, 0.8, 1.0))
	gate.used.connect(_on_gate_used.bind(id))


func _on_gate_used(_by: Node3D, id: StringName) -> void:
	var next := pens.find(id) + 1
	if next < pens.size():
		Game.goto_chapter(chapter_id, pens[next])
	else:
		finish()
