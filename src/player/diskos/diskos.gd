class_name Diskos
extends Node3D
## The Wanderer's weapon, lantern and beacon. It owns its charge, light, noise and edge.
##
## It knows nothing about the body that holds it: player states move, this strikes. Effects and
## sound hang on its signals.

## A blow leaves the hand. [param index] is its place in the chain, from 0.
signal swung(index: int)
signal swing_ended
signal struck(target: Hurtbox, info: DamageInfo)
signal gathering
signal roared
## The last of the charge is gone.
signal ran_dry

@export var tuning: DiskosTuning
@export var edge: Hitbox
@export var roar_area: Hitbox
@export var light: DiskosLight
## Whoever holds it, named as the source of blows and noise.
@export var bearer: Node3D

var charge := 0.0
## Share of the usual drain while it shines, and the charge that stays in it whatever is done. For
## the place where he first learns to use it as a lamp.
var thrift := 1.0
var least := 0.0
var spinning := false
## Strikes with one hand while the other carries.
var one_handed := false
var attack := Attack.new()

var _chain_index := -1
var _idle_for := 0.0
var _until_hum := 0.0
var _reported_charge := -1.0


func _ready() -> void:
	charge = tuning.full_charge
	edge.landed.connect(_on_landed)
	light.setup(tuning)
	var sphere := SphereShape3D.new()
	sphere.radius = tuning.roar_reach
	(roar_area.get_child(0) as CollisionShape3D).shape = sphere


func _physics_process(delta: float) -> void:
	if attack.advance(delta):
		_on_phase_changed()
	_run_charge(delta)
	if spinning:
		_until_hum -= delta
		if _until_hum <= 0.0:
			_until_hum = tuning.hum_interval
			_make_noise(tuning.spin_noise)


# --- Verbs ---


## Wakes the disc or lets it rest. Without charge it will not wake.
func spin(on: bool) -> void:
	if on == spinning or (on and charge <= 0.0):
		return
	spinning = on
	_until_hum = 0.0
	light.set_spinning(on)
	Audio.sfx(&"diskos_spin_up" if on else &"diskos_spin_down", global_position)
	_report()


## Begins the next blow of the chain, or the first if the last one has settled.
func strike() -> void:
	var may_follow := not attack.is_over() and attack.can_chain()
	_chain_index = (_chain_index + 1) % tuning.chain.size() if may_follow else 0
	edge.deactivate()
	attack.begin(tuning.one_handed if one_handed else tuning.chain[_chain_index])


func can_roar() -> bool:
	return charge >= tuning.roar_cost


## Light and sound of the Roar being gathered; [method roar] lets it go.
func gather() -> void:
	light.gather(tuning.roar_gather)
	Audio.sfx(&"diskos_gather", global_position)
	gathering.emit()


func roar() -> void:
	if not can_roar():
		return
	_spend(tuning.roar_cost)
	light.flash(tuning.roar_light_radius, tuning.roar_flash_time)
	Audio.sfx(&"diskos_roar", global_position)
	Events.camera_shaken.emit(0.55, global_position)
	_make_noise(tuning.roar_noise)
	var info := DamageInfo.create(tuning.roar_damage, &"roar", bearer, tuning.roar_stagger)
	roar_area.activate(info)
	roar_area.deactivate()
	roared.emit()


## Breaks off whatever is under way.
func break_off() -> void:
	if attack.phase == Attack.Phase.SWING:
		swing_ended.emit()
	attack.stop()
	edge.deactivate()
	light.release()


## All the charge back at once, at a fire-hole.
func refill() -> void:
	charge = tuning.full_charge
	_report()


func charge_ratio() -> float:
	return charge / tuning.full_charge


# --- Aim ---


## Turns [param asked] towards the best foe within reach, or returns it unchanged.
func assist_aim(asked: Vector3) -> Vector3:
	var best := asked
	var best_score := INF
	for foe in _foes_near():
		var offset := (foe.global_position - bearer.global_position) * Vector3(1.0, 0.0, 1.0)
		var angle := rad_to_deg(asked.angle_to(offset))
		if angle > tuning.aim_angle or offset.length() < 0.05:
			continue
		# A foe straight ahead beats one that is a little nearer but off to the side.
		var score := offset.length() + angle * 0.03
		if score < best_score:
			best_score = score
			best = offset.normalized()
	return best


func is_foe_close() -> bool:
	for foe in _foes_near():
		var offset := (foe.global_position - bearer.global_position) * Vector3(1.0, 0.0, 1.0)
		if offset.length() <= tuning.arm_length and offset.dot(-bearer.global_basis.z) > 0.0:
			return true
	return false


func _foes_near() -> Array[Hurtbox]:
	var sphere := SphereShape3D.new()
	sphere.radius = tuning.aim_range
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, bearer.global_position + Vector3.UP)
	query.collision_mask = Layers.HURTBOX
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var foes: Array[Hurtbox] = []
	for overlap in get_world_3d().direct_space_state.intersect_shape(query):
		var foe := overlap["collider"] as Hurtbox
		if foe == null or foe.team == edge.team:
			continue
		if foe.health == null or not foe.health.is_depleted():
			foes.append(foe)
	return foes


# --- Workings ---


func _on_phase_changed() -> void:
	if attack.phase == Attack.Phase.SWING:
		_swing()
	elif edge.is_active():
		edge.deactivate()
		swing_ended.emit()


func _swing() -> void:
	var blow := attack.blow
	var power := spin_power()
	_spend(tuning.strike_cost)
	light.flash(tuning.flash_radius, tuning.flash_time)
	Audio.sfx(&"diskos_swing", global_position)
	_make_noise(tuning.strike_noise)
	edge.activate(DamageInfo.create(blow.damage * power, &"blade", bearer, blow.stagger))
	swung.emit(_chain_index)


## What charge and spin do to a blow.
func spin_power() -> float:
	if charge <= 0.0:
		return tuning.empty_damage
	return tuning.spin_damage if spinning else 1.0


func _on_landed(target: Hurtbox, info: DamageInfo) -> void:
	TimeFlow.hit_stop(get_tree(), attack.blow.hit_stop)
	Audio.sfx(&"diskos_hit", info.at)
	Events.camera_shaken.emit(attack.blow.shake, info.at)
	struck.emit(target, info)


func _run_charge(delta: float) -> void:
	_idle_for += delta
	if spinning:
		_spend(tuning.spin_drain * thrift * delta)
	elif _idle_for >= tuning.recovery_delay and charge < tuning.full_charge:
		charge = minf(charge + tuning.recovery * delta, tuning.full_charge)
		_report()


func _spend(amount: float) -> void:
	_idle_for = 0.0
	if charge <= 0.0:
		return
	charge = maxf(charge - amount, minf(least, charge))
	if charge <= 0.0:
		ran_dry.emit()
		spin(false)
	_report()


## Tells the world about the charge, but not sixty times a second.
func _report() -> void:
	if absf(charge - _reported_charge) >= 1.0 or is_zero_approx(charge) or not spinning:
		_reported_charge = charge
		Events.diskos_changed.emit(charge, spinning)


func _make_noise(radius: float) -> void:
	Events.noise_made.emit(global_position, radius, bearer)
