extends GutTest
## Attack timing, and damage on its only road: hitbox, hurtbox, health.


func _blow() -> BlowTuning:
	var blow := BlowTuning.new()
	blow.draw_back = 0.1
	blow.swing = 0.1
	blow.settle = 0.2
	blow.chain_after = 0.15
	return blow


func test_an_attack_runs_through_its_phases() -> void:
	var attack := Attack.new()
	attack.begin(_blow())
	assert_true(attack.can_cancel())
	assert_true(attack.advance(0.11), "drawn back")
	assert_eq(attack.phase, Attack.Phase.SWING)
	assert_false(attack.can_cancel())
	assert_false(attack.can_chain())
	attack.advance(0.1)
	assert_eq(attack.phase, Attack.Phase.SETTLE)
	assert_false(attack.can_chain(), "0.21 is too early")
	attack.advance(0.05)
	assert_true(attack.can_chain())
	attack.advance(0.2)
	assert_true(attack.is_over())


func test_a_held_attack_waits() -> void:
	var attack := Attack.new()
	attack.begin(_blow())
	attack.is_held = true
	attack.advance(1.0)
	assert_eq(attack.phase, Attack.Phase.DRAW_BACK)
	attack.is_held = false
	attack.advance(0.01)
	assert_eq(attack.phase, Attack.Phase.SWING)


func test_the_whole_lunge_is_done_when_the_swing_ends() -> void:
	var attack := Attack.new()
	attack.begin(_blow())
	assert_almost_eq(attack.lunge_share(), 0.0, 0.001)
	attack.advance(0.2)
	assert_almost_eq(attack.lunge_share(), 1.0, 0.001)


func _target(team: StringName, at: Vector3) -> Hurtbox:
	var health := Health.new()
	var hurtbox := Hurtbox.new()
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	hurtbox.add_child(shape)
	hurtbox.add_child(health)
	hurtbox.health = health
	hurtbox.team = team
	hurtbox.position = at
	add_child_autofree(hurtbox)
	return hurtbox


func _hitbox() -> Hitbox:
	var hitbox := Hitbox.new()
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	hitbox.add_child(shape)
	hitbox.team = &"redoubt"
	add_child_autofree(hitbox)
	return hitbox


func test_a_hitbox_strikes_each_foe_once_and_no_friend() -> void:
	var foe := _target(&"night", Vector3(0.3, 0, 0))
	var friend := _target(&"redoubt", Vector3(0, 0, 0.3))
	var hitbox := _hitbox()
	await wait_physics_frames(2)
	hitbox.activate(DamageInfo.create(10.0, &"blade"))
	await wait_physics_frames(4)
	hitbox.deactivate()
	assert_eq(foe.health.current, 90.0)
	assert_eq(friend.health.current, 100.0)


func test_a_safe_moment_lets_blows_pass() -> void:
	var foe := _target(&"night", Vector3.ZERO)
	watch_signals(foe)
	foe.make_safe(0.1)
	assert_false(foe.receive(DamageInfo.create(10.0, &"bite")))
	assert_signal_emitted(foe, "evaded")
	await wait_physics_frames(8)
	assert_true(foe.receive(DamageInfo.create(10.0, &"bite")))


func test_health_is_depleted_once() -> void:
	var foe := _target(&"night", Vector3.ZERO)
	watch_signals(foe.health)
	foe.receive(DamageInfo.create(150.0, &"blade"))
	foe.receive(DamageInfo.create(10.0, &"blade"))
	assert_eq(foe.health.current, 0.0)
	assert_signal_emit_count(foe.health, "depleted", 1)


func test_invulnerable_means_invulnerable() -> void:
	Settings.set_value(&"game.invulnerable", true)
	assert_eq(Balance.damage_taken(), 0.0)
	Settings.set_value(&"game.invulnerable", false)
	Settings.set_value(&"game.difficulty", "lone")
	assert_eq(Balance.damage_taken(), 1.5)
	Settings.reset()
