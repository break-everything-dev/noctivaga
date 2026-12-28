class_name DamageInfo
extends RefCounted
## One blow, on its way from a [Hitbox] through a [Hurtbox] to a [Health].

var amount := 0.0
## What struck: [code]&"blade"[/code] and [code]&"roar"[/code] from the Diskos. From creatures it is
## their name as in the text ids [code]destroyed.*[/code], for example [code]&"hound"[/code].
var kind: StringName = &""
## The one responsible, for turning towards and for sound. May be null.
var source: Node3D
## Flat push direction, normalised.
var direction := Vector3.ZERO
## Seconds the victim reels.
var stagger := 0.0
## Where the blow landed. Filled in by the hitbox.
var at := Vector3.ZERO


static func create(
	new_amount: float, new_kind: StringName, new_source: Node3D = null, new_stagger: float = 0.0
) -> DamageInfo:
	var info := DamageInfo.new()
	info.amount = new_amount
	info.kind = new_kind
	info.source = new_source
	info.stagger = new_stagger
	return info


func copy() -> DamageInfo:
	var info := DamageInfo.create(amount, kind, source, stagger)
	info.direction = direction
	info.at = at
	return info
