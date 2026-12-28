class_name Health
extends Node
## How much someone can still take. Damage arrives only through a [Hurtbox].

signal damaged(info: DamageInfo)
signal healed(amount: float)
## Sent once, when nothing is left.
signal depleted(info: DamageInfo)

@export var maximum := 100.0

var current := 0.0


func _ready() -> void:
	current = maximum


func ratio() -> float:
	return current / maximum


func is_depleted() -> bool:
	return current <= 0.0


func damage(info: DamageInfo) -> void:
	if is_depleted() or info.amount <= 0.0:
		return
	current = maxf(current - info.amount, 0.0)
	damaged.emit(info)
	if is_depleted():
		depleted.emit(info)


func heal(amount: float) -> void:
	var before := current
	current = minf(current + amount, maximum)
	if current > before:
		healed.emit(current - before)


func restore() -> void:
	heal(maximum)
