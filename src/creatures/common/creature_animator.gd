class_name CreatureAnimator
extends Node
## Shows what a creature does: picks the gait that fits its speed, matches the feet to the ground,
## and leans, dips and tilts the body with its motion.
##
## All timing comes from tuning; animations are stretched to fit. Until a model exists, a plain
## stand-in of the right size takes its place and every call still works.

const _OUTLINE := preload("res://src/fx/outline/outline.tres")
const _BLEND := 0.22
const _ACTION_BLEND := 0.12
const _STANDING := 0.2
## Change of the glare each second.
const _GLARE_SPEED := 22.0
## Where the light of the eyes hangs: before and above the skull, so that it falls on the face.
const _GLOW_AT := Vector3(0.0, 0.3, 0.55)
## How far a gait may be sped up or slowed down before another one takes over.
const _SLOWEST := 0.6
const _FASTEST := 1.55
## What to show while a clip has not been made.
const _FALLBACKS: Dictionary[StringName, StringName] = {
	&"trot": &"walk",
	&"run": &"trot",
	&"circle_left": &"trot",
	&"circle_right": &"trot",
	&"sniff": &"idle",
	&"growl_crouch": &"idle",
	&"lunge": &"run",
	&"bite": &"idle",
	&"howl": &"idle",
	&"hurt": &"idle",
	&"crouch_hide": &"idle",
	&"flinch_light": &"hurt",
	&"throw": &"idle",
	&"swing": &"throw",
	&"look": &"idle",
	&"stagger": &"hurt",
	&"carry_walk": &"walk",
	&"reach": &"idle",
	&"turn": &"idle",
	&"idle": &"glide",
}

## Folder and file name of the model under assets/models.
@export var model_name: StringName = &""
## Holds the visible body; turned half around, because models face +Z.
@export var model: Node3D
## Size of the stand-in, and whether it goes on four legs.
@export var stand_in_size := Vector3(0.7, 1.8, 0.7)
@export var stand_in_colour := Color(0.3, 0.27, 0.25)

## Null while there is no model.
var skeleton: Skeleton3D
var clips: AnimationPlayer
## How brightly the eyes burn, relative to rest. Eased, so set it and forget it.
var glare := 1.0
## The Wanderer is near enough to have to see it.
var is_close := false
## Extra height of the body over the ground, for effects such as sinking when it dies.
var lift := 0.0

var _eyes: Array[BaseMaterial3D] = []
var _eye_light: Array[float] = []
var _shown_glare := 1.0
var _parts: Array[GeometryInstance3D] = []
var _shown_outline := 0.0
## Its own copy: a value for each instance would trip the engine when a body with materials of its
## own is taken away.
var _outline := _OUTLINE.duplicate() as ShaderMaterial
var _glow: OmniLight3D
var _mover: CreatureMover
var _tuning: CreatureTuning
var _speeds: Dictionary[StringName, float] = {}
var _gait: StringName = &""
var _asked_gait: StringName = &""
var _action_left := 0.0
## Seconds until the blow of the current action falls. 0 for none.
var _until_blow := 0.0
var _look: CreatureLook
var _roll := Vector2.ZERO
var _pitch := Vector2.ZERO


func setup(mover: CreatureMover, tuning: CreatureTuning) -> void:
	_mover = mover
	_tuning = tuning
	for clip: StringName in tuning.gaits:
		_speeds[clip] = MotionData.speed_of(model_name, clip, tuning.gaits[clip])
	var path := "res://assets/models/%s/%s.glb" % [model_name, model_name]
	if ResourceLoader.exists(path):
		_adopt((load(path) as PackedScene).instantiate())
	else:
		model.add_child(StandIn.build(stand_in_size, stand_in_colour))


## Plays a full-body action over the gait, stretched to [param seconds] if given. A looping one
## stays until [method stop_action] or the next action.
func play(action: StringName, seconds: float = 0.0, blend: float = _ACTION_BLEND) -> void:
	var length := length_of(action)
	_until_blow = 0.0
	_action_left = seconds if seconds > 0.0 else length
	_gait = &""
	var clip := _resolve(action)
	if clip == &"":
		return
	var pace := 1.0
	if seconds > 0.0 and is_finite(length):
		pace = length / seconds
	clips.speed_scale = 1.0
	clips.play(clip, blend, pace)
	# The same clip twice in a row has to start again, not go on.
	if is_finite(length):
		clips.seek(0.0, false)


## Plays a blow so that it falls exactly [param tell] seconds from now, wherever in the clip that
## is: the drawing back is stretched to fit, the rest keeps its own pace. What is seen to strike
## is then what hurts.
func play_blow(action: StringName, tell: float, recovery: float) -> void:
	var falls_at := MotionData.strike_of(model_name, action).x
	if falls_at <= 0.0 or clips == null or not clips.has_animation(action):
		play(action, tell + recovery)
		return
	play(action, 0.0)
	_action_left = tell + recovery
	_until_blow = tell
	clips.speed_scale = falls_at / tell


func stop_action() -> void:
	_action_left = 0.0
	_until_blow = 0.0


## Stays in the last pose of the current action for good.
func hold() -> void:
	_action_left = INF


## Shows this gait for now, whatever would fit the speed best. Call it every tick.
func show_gait(gait: StringName) -> void:
	_asked_gait = gait


func is_acting() -> bool:
	return _action_left > 0.0


## Seconds a clip lasts: endless if it loops, a second if it does not exist.
func length_of(action: StringName) -> float:
	var clip := _resolve(action)
	if clip == &"":
		return 1.0
	var animation := clips.get_animation(clip)
	return INF if animation.loop_mode != Animation.LOOP_NONE else animation.length


## Where a bone is now, or [param otherwise] while there is no model.
func bone_at(bone: String, otherwise: Vector3) -> Vector3:
	if skeleton == null or skeleton.find_bone(bone) < 0:
		return otherwise
	var pose := skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	return skeleton.global_transform * pose.origin


## Turns the head towards something while the body carries on; null lets go.
func look_at(target: Node3D) -> void:
	if _look != null:
		_look.follow(target)


## Once every physics tick: gait and posture. The creature calls it, so that both are drawn
## interpolated like the rest of the body.
func pose(delta: float) -> void:
	_action_left -= delta
	if _until_blow > 0.0:
		_until_blow -= delta
		if _until_blow <= 0.0 and clips != null:
			clips.speed_scale = 1.0
	if _action_left <= 0.0:
		_show_gait()
	_show_posture(delta)
	_show_glare(delta)
	_show_outline(delta)


func _show_gait() -> void:
	if clips == null:
		return
	var speed := _mover.speed()
	var gait := _asked_gait if _asked_gait != &"" else _pick_gait(speed)
	_asked_gait = &""
	var clip := _resolve(gait)
	if clip == &"":
		return
	if gait != _gait:
		_gait = gait
		clips.play(clip, _BLEND)
	var made_for := _speeds.get(gait, 0.0) as float
	clips.speed_scale = 1.0
	if made_for > 0.0:
		clips.speed_scale = clampf(speed / made_for, _SLOWEST * 0.8, _FASTEST * 1.1)
		if _mover.is_backing_away() and not gait.begins_with("circle"):
			clips.speed_scale *= -1.0


## Keeps the current gait as long as it can be stretched to fit, so that gaits never flicker.
func _pick_gait(speed: float) -> StringName:
	if speed < _STANDING:
		return &"idle"
	var made_for := _speeds.get(_gait, 0.0) as float
	if made_for > 0.0 and speed > made_for * _SLOWEST and speed < made_for * _FASTEST:
		return _gait
	var best: StringName = &"idle"
	var best_misfit := INF
	for gait in _speeds:
		if _speeds[gait] <= 0.0:
			continue
		var misfit := absf(log(speed / _speeds[gait]))
		if misfit < best_misfit:
			best = gait
			best_misfit = misfit
	return best


func _show_posture(delta: float) -> void:
	var sideways := _mover.turning * _mover.speed()
	var roll := clampf(sideways * _tuning.lean, -_tuning.most_lean, _tuning.most_lean)
	var pitch := clampf(_mover.push * _tuning.pitch, -_tuning.most_lean, _tuning.most_lean)
	_roll = Springs.damp(_roll.x, roll, _roll.y, _tuning.posture_time, delta)
	_pitch = Springs.damp(_pitch.x, pitch, _pitch.y, _tuning.posture_time, delta)
	var up := _mover.ground * Basis(Vector3.UP, _mover.heading)
	up = Vector3.UP.lerp(up, _tuning.slope_following).normalized()
	var tilt := Basis(Quaternion(Vector3.UP, up))
	var lean := Basis.from_euler(Vector3(deg_to_rad(_pitch.x), 0.0, deg_to_rad(_roll.x)))
	model.basis = tilt * lean * Basis(Vector3.UP, PI)
	model.position.y = lift


func _show_glare(delta: float) -> void:
	var wanted := maxf(glare, _tuning.near_glare) if is_close else glare
	if is_equal_approx(_shown_glare, wanted):
		return
	_shown_glare = move_toward(_shown_glare, wanted, _GLARE_SPEED * delta)
	for index in _eyes.size():
		_eyes[index].emission_energy_multiplier = _eye_light[index] * _shown_glare
	if _glow != null:
		_glow.visible = _shown_glare > 1.01
		_glow.light_energy = (_shown_glare - 1.0) * _tuning.glow_energy


## Eyes are two dots at the distance of a fight. What shows a blow coming is their light on the
## muzzle and on the ground beneath it.
func _add_glow(bone: int) -> void:
	var socket := BoneAttachment3D.new()
	socket.bone_name = skeleton.get_bone_name(bone)
	skeleton.add_child(socket)
	_glow = OmniLight3D.new()
	_glow.light_color = _tuning.glow_colour
	_glow.omni_range = _tuning.glow_range
	_glow.visible = false
	var ahead := skeleton.get_bone_global_rest(bone).basis.inverse() * _GLOW_AT
	_glow.position = ahead
	socket.add_child(_glow)


func _show_outline(delta: float) -> void:
	var wanted := _tuning.outline_strength if is_close else 0.0
	if is_equal_approx(_shown_outline, wanted):
		return
	_shown_outline = move_toward(_shown_outline, wanted, delta)
	_outline.set_shader_parameter(&"strength", _shown_outline)
	for part in _parts:
		part.material_overlay = _outline if _shown_outline > 0.0 else null


## A body must not be taken away with the outline still on it.
func _exit_tree() -> void:
	_shown_outline = 0.0
	for part in _parts:
		part.material_overlay = null


## Each creature gets eyes of its own: the material is shared by the whole kind.
func _find_eyes(body: Node3D) -> void:
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		_parts.append(part)
		for index in part.mesh.get_surface_count():
			var material := part.get_active_material(index) as BaseMaterial3D
			if material == null or not material.emission_enabled:
				continue
			material = material.duplicate()
			part.set_surface_override_material(index, material)
			_eyes.append(material)
			_eye_light.append(material.emission_energy_multiplier)


func _adopt(body: Node3D) -> void:
	model.add_child(body)
	_find_eyes(body)
	clips = body.find_children("*", "AnimationPlayer", true, false)[0]
	var skeletons := body.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	skeleton = skeletons[0]
	if skeleton.find_bone("head") >= 0:
		_look = CreatureLook.new()
		skeleton.add_child(_look)
		_look.fit(skeleton, skeleton.find_bone("head"))
		_add_glow(skeleton.find_bone("head"))


## The clip itself, a similar one, or nothing.
func _resolve(clip: StringName) -> StringName:
	if clips == null:
		return &""
	var wanted := clip
	while not clips.has_animation(wanted):
		if not _FALLBACKS.has(wanted):
			return &""
		wanted = _FALLBACKS[wanted]
	return wanted
