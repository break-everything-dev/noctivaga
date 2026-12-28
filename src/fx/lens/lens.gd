class_name Lens
extends Node
## Everything between the Land and the eye: grain, listening, dread, hurt, and the beats of the
## Word as rings that run over the ground. (Thrown stones are drawn by [EchoField].)
##
## One per scene with a camera. It follows [code]Events[/code] by itself; the methods are for
## cutscenes and tests.

const MOST_RINGS := 16
## Metres per second of a ring; the shader's call_speed.
const SPEED := 26.0

@export_range(0.0, 1.0) var listen := 0.0
@export_range(0.0, 1.0) var dread := 0.0
## Seconds to sink into listening, the same as the player's.
@export var sink_time := 0.45
## Seconds for dread to follow a change; it leaves more slowly than it comes.
@export var dread_time := 1.2
## Metres that a beat travels before it is gone.
@export var call_reach := 95.0

var _listening := false
var _dread_wanted := 0.0
var _hurt := 0.0
var _rings: Array[Dictionary] = []

@onready var _veil: MeshInstance3D = $Veil
@onready var _aether := _veil.material_override as ShaderMaterial
@onready var _glass := ($Canvas/Glass as ColorRect).material as ShaderMaterial


func _ready() -> void:
	_veil.custom_aabb = VastMesh.EVERYWHERE
	Events.listening_changed.connect(set_listening)
	Events.dread_changed.connect(set_dread)
	Events.player_hurt.connect(func(_amount: float, _source: Node) -> void: hurt(1.0))
	Events.aether_beat.connect(
		func(at: Vector3, weight: float, _source: Node) -> void: beat(at, weight)
	)
	Settings.changed.connect(func(_key: StringName, _value: Variant) -> void: _read_settings())
	_read_settings()


func set_listening(on: bool) -> void:
	_listening = on


func set_dread(amount: float) -> void:
	_dread_wanted = clampf(amount, 0.0, 1.0)


## A pulse at the edge of sight. [code]comfort.flashes[/code] softens it.
func hurt(amount: float) -> void:
	_hurt = maxf(_hurt, amount * lerpf(0.35, 1.0, Settings.get_value(&"comfort.flashes")))


## One beat of the Word or of a call: a ring that runs outward over the ground.
func beat(at: Vector3, weight: float) -> void:
	if _rings.size() == MOST_RINGS:
		_rings.pop_front()
	_rings.append({"at": at, "age": 0.0, "weight": weight})


func _process(delta: float) -> void:
	var wanted := 1.0 if _listening else 0.0
	listen = move_toward(listen, wanted, delta / sink_time)
	var pace := dread_time if _dread_wanted > dread else dread_time * 2.5
	dread = move_toward(dread, _dread_wanted, delta / pace)
	_hurt = move_toward(_hurt, 0.0, delta * 1.7)
	_glass.set_shader_parameter(&"listen", smoothstep(0.0, 1.0, listen))
	_glass.set_shader_parameter(&"dread", dread)
	_glass.set_shader_parameter(&"hurt", _hurt * _hurt)
	_glass.set_shader_parameter(
		&"pixel", maxf(get_viewport().get_visible_rect().size.y / 1080.0, 1.0)
	)
	_age_rings(delta)


func _age_rings(delta: float) -> void:
	var places := PackedVector4Array()
	var kinds := PackedVector4Array()
	var alive: Array[Dictionary] = []
	for ring in _rings:
		ring["age"] = (ring["age"] as float) + delta
		if (ring["age"] as float) > call_reach / SPEED + 0.6:
			continue
		alive.append(ring)
		var at: Vector3 = ring["at"]
		places.append(Vector4(at.x, at.y, at.z, ring["age"]))
		kinds.append(Vector4(ring["weight"], call_reach, 0.0, 0.0))
	_rings = alive
	_veil.visible = not alive.is_empty() or listen > 0.001
	if not _veil.visible:
		return
	places.resize(MOST_RINGS)
	kinds.resize(MOST_RINGS)
	_aether.set_shader_parameter(&"ring_at", places)
	_aether.set_shader_parameter(&"ring_kind", kinds)
	_aether.set_shader_parameter(&"ring_count", alive.size())
	_aether.set_shader_parameter(&"listen", listen)


func _read_settings() -> void:
	_glass.set_shader_parameter(&"brightness", Settings.get_value(&"video.brightness"))
