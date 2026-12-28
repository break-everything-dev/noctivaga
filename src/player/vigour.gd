class_name Vigour
extends Health
## The Wanderer's strength to go on. Recovers a little by itself and fully at a fire-hole.

@export var hurtbox: Hurtbox

var _tuning: PlayerTuning
var _unhurt_for := 0.0


func _ready() -> void:
	_tuning = (owner as Player).tuning
	maximum = _tuning.vigour
	super()
	damaged.connect(_on_damaged)
	healed.connect(_on_healed)
	depleted.connect(_on_depleted)


func _physics_process(delta: float) -> void:
	# Read every tick, so that a change of difficulty or assist counts at once.
	hurtbox.damage_scale = Balance.damage_taken()
	_unhurt_for += delta
	var may_recover := not is_depleted() and ratio() < _tuning.recovery_ceiling
	if may_recover and _unhurt_for >= _tuning.recovery_delay:
		heal(_tuning.recovery_per_second * delta)


func _on_damaged(info: DamageInfo) -> void:
	_unhurt_for = 0.0
	hurtbox.make_safe(_tuning.hurt_safe_time)
	Events.player_hurt.emit(info.amount, info.source)
	Events.vigour_changed.emit(ratio())


func _on_healed(_amount: float) -> void:
	Events.vigour_changed.emit(ratio())


func _on_depleted(info: DamageInfo) -> void:
	Game.destroyed(info.kind)
