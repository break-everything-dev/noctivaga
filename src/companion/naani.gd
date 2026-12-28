# gdlint: disable=max-public-methods
# (This is a front door, like the player's: many short methods, no work of its own.)
class_name Naani
extends CharacterBody3D
## Naani, who walks on his left.
##
## This class is the front door for chapters, creatures and the player. The work is done by her
## parts: [Wayfinder] (where to be), [Ears] (what is out there), [Aid] (her stones), [Strength],
## [Life] (everything that is not necessary) and her states.

## Something has caught her. He has [param seconds] to strike it.
signal seized(captor: Node3D, seconds: float)
signal freed

const GROUP := Bond.COMPANION_GROUP

@export var tuning: CompanionTuning
## How her feet move.
@export var gait: PlayerTuning

## Off, she stays where she is and waits for a scene.
var follows := true
var is_crouched := false

var _him: Player
var _hidden_for := 0.0
var _hide_again_in := 0.0
var _pushing_for := 0.0
var _safe_until := 0.0
var _clock := 0.0
var _until_care := -1.0

@onready var locomotion: Locomotion = %Locomotion
@onready var states: StateMachine = %States
@onready var animator: NaaniAnimator = %Animator
@onready var wayfinder: Wayfinder = %Wayfinder
@onready var ears: Ears = %Ears
@onready var aid: Aid = %Aid
@onready var strength: Strength = %Strength
@onready var life: Life = %Life
## Her voice in the aether. Chapters let it answer.
@onready var presence: AetherSource = %Presence
@onready var hurtbox: Hurtbox = %Hurtbox
@onready var _perceptible: Perceptible = %Perceptible
@onready var _agent: NavigationAgent3D = %Agent


func _ready() -> void:
	add_to_group(GROUP)
	locomotion.setup(self, gait, ((%Collision as BodyShape).shape as CapsuleShape3D).radius)
	hurtbox.struck.connect(_on_struck)
	ears.warned.connect(_on_warned)
	ears.all_clear.connect(func() -> void: _hidden_for = 0.0)
	Events.player_ready.connect(_meet)
	Events.player_hurt.connect(_on_he_was_hurt)
	Events.attack_telegraphed.connect(_on_attack_telegraphed)
	_meet(get_tree().get_first_node_in_group(Player.GROUP) as Player)


func _physics_process(delta: float) -> void:
	_clock += delta
	_hide_again_in -= delta
	if _hidden_for > 0.0:
		_stay_hidden(delta)
	if _until_care > 0.0:
		_until_care -= delta
		if _until_care <= 0.0:
			_care_for_him()
	# So that creatures leave her room.
	NavigationServer3D.agent_set_velocity(_agent.get_rid(), locomotion.flat_velocity)


# --- For chapters ---


## Stops following him, or starts again.
func set_following(on: bool) -> void:
	follows = on


## Walks to a point by herself and returns on arrival (or when blocked for good).
func walk_to(point: Vector3, speed: float = 1.6) -> void:
	states.travel(&"Scripted", {"point": point, "speed": speed})
	await (states.current as NaaniScriptedState).arrived


func place_at(where: Transform3D) -> void:
	global_position = where.origin
	rotation = Vector3(0.0, where.basis.get_euler().y, 0.0)
	locomotion.halt()
	reset_physics_interpolation()
	if states.current != null:
		states.travel(&"Follow")


## Plays a full-body animation until it ends; a looping one until [method release].
func play_animation(animation: StringName) -> void:
	states.travel(&"Act", {"animation": animation})


func release() -> void:
	states.travel(&"Follow")


## Falls in the middle of a step, and lies there until he carries her.
func collapse() -> void:
	states.travel(&"Lie")


# --- What others ask her ---


func him() -> Player:
	return _him if is_instance_valid(_him) else null


## True while she decides for herself: not caught, not carried, not in a scene.
func is_herself() -> bool:
	return states.is_in(&"Follow") or states.is_in(&"Hand") or states.is_in(&"Rest")


func is_at_peace() -> bool:
	return is_herself() and ears.nearest_hunter() == null and not is_hiding()


func is_hiding() -> bool:
	return _hidden_for > 0.0


func has_free_hands() -> bool:
	return states.is_in(&"Follow") or states.is_in(&"Hand")


func flat_to(point: Vector3) -> Vector3:
	return (point - global_position) * Vector3(1.0, 0.0, 1.0)


func can_see(point: Vector3) -> bool:
	var eyes := global_position + Vector3.UP * 1.55
	var query := PhysicsRayQueryParameters3D.create(eyes, point, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Something has laid hold of her. Returns false if she slipped away.
func seize(captor: Node3D) -> bool:
	if _clock < _safe_until or states.is_in(&"Held") or states.is_in(&"Carried"):
		return false
	if captor is SilentOne or not captor.has_method(&"hold"):
		states.travel(&"Evade", {"from": captor})
		return false
	states.travel(&"Held", {"captor": captor})
	return true


## Whether a blow meant for her can reach her at all just now.
func can_be_caught() -> bool:
	return _clock >= _safe_until and is_herself()


func be_safe_for(seconds: float) -> void:
	_safe_until = maxf(_safe_until, _clock + seconds)


# --- What her states ask ---


func set_crouched(crouched: bool) -> void:
	is_crouched = crouched
	_perceptible.profile = gait.crouch_profile if crouched else 1.0
	(%Collision as BodyShape).set_crouched(crouched)


## Turns her head. She looks where she hears, before anything else.
func look_at_something(target: Node3D) -> void:
	animator.look_at(target)


## The hand that he holds pulls: down, when she is down.
func _stay_hidden(delta: float) -> void:
	var before := _hidden_for
	_hidden_for -= delta
	var player := him()
	if player == null:
		return
	_pushing_for = _pushing_for + delta if player.input.move().length() > 0.8 else 0.0
	if _pushing_for > tuning.let_up_after or ears.nearest_hunter() != null:
		_hidden_for = 0.0
	player.bond.pulls_down = is_hiding() and player.bond.companion == self
	var is_half_over := before > tuning.hold_down_time * 0.5
	if is_half_over and _hidden_for <= tuning.hold_down_time * 0.5 and ears.worry != null:
		Speech.bark(&"naani_asks_to_wait", self)
	if not is_hiding():
		_hide_again_in = tuning.hold_down_rest


func _meet(player: Node3D) -> void:
	_him = player as Player
	if _him == null:
		return
	if not _him.hand_taken.is_connected(_on_hand_taken):
		_him.hand_taken.connect(_on_hand_taken)
		_him.hand_dropped.connect(_on_hand_dropped)
		_him.picked_up.connect(_on_picked_up)
		_him.put_down_burden.connect(_on_put_down)


func _on_warned(creature: Creature) -> void:
	look_at_something(creature)
	animator.point_at(creature)
	var warning := ears.warning_for(creature)
	var is_near := creature.distance_to(global_position) < warning.hides_within
	if is_near and _hide_again_in <= 0.0:
		_hidden_for = tuning.hold_down_time
		_pushing_for = 0.0


## A blow is coming. If it is for him and he cannot see it, she cries out; if it is for her, she
## tries not to be there.
func _on_attack_telegraphed(node: Node3D, seconds: float) -> void:
	var creature := node as Creature
	if creature == null or not is_herself():
		return
	if creature.quarry == self:
		if randf() < tuning.slips_away and not strength.is_tired():
			be_safe_for(seconds + 0.4)
			states.travel(&"Evade", {"from": creature, "wait": maxf(seconds - 0.35, 0.0)})
	elif not PlayerView.contains(creature, 45.0):
		look_at_something(creature)
		Speech.bark(&"naani_urgent", self)


func _on_struck(info: DamageInfo) -> void:
	if info.source != null and can_be_caught():
		seize(info.source)


func _on_he_was_hurt(_amount: float, _source: Node) -> void:
	if is_herself():
		look_at_something(him())
		_until_care = 3.0


## Once it is over, and only if it was bad.
func _care_for_him() -> void:
	if not is_at_peace():
		_until_care = 2.0
	elif him() != null and him().vigour.ratio() < 0.6:
		look_at_something(him())
		Speech.bark(&"naani_sees_him_hurt", self)


func _on_hand_taken(who: Node3D) -> void:
	if who == self and is_herself():
		states.travel(&"Hand")


func _on_hand_dropped() -> void:
	if states.is_in(&"Hand"):
		states.travel(&"Follow", {"let_go": true})


func _on_picked_up(burden: Node3D) -> void:
	if burden == self:
		states.travel(&"Carried")


func _on_put_down(burden: Node3D) -> void:
	if burden == self:
		states.travel(&"Lie", {"laid_down": true})
