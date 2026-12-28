extends GutTest
## Light, sight and hearing: the rules the player's stealth rests on.

var _senses: Senses
var _prey: Perceptible
var _body: Node3D


func before_each() -> void:
	LightField.ambient = 0.0
	LightField.clear_cache()
	_body = Node3D.new()
	_body.add_to_group(&"creature")
	add_child_autofree(_body)
	_senses = Senses.new()
	_senses.body = _body
	_senses.profile = SensesProfile.new()
	_senses.position = Vector3(0, 1.5, 0)
	_body.add_child(_senses)
	_prey = Perceptible.new()
	_prey.body = _prey
	add_child_autofree(_prey)


func after_each() -> void:
	LightField.ambient = 0.0


func _light(at: Vector3, radius: float, strength: float = 1.0) -> LightSource3D:
	var light := LightSource3D.new()
	light.position = at
	light.radius = radius
	light.strength = strength
	add_child_autofree(light)
	return light


func test_light_falls_off_and_adds_up() -> void:
	_light(Vector3.ZERO, 10.0)
	var near := LightField.exposure_at(Vector3(1, 0, 0))
	var far := LightField.exposure_at(Vector3(8, 0, 0))
	assert_gt(near, 0.9)
	assert_between(far, 0.05, 0.3)
	assert_eq(LightField.exposure_at(Vector3(11, 0, 0)), 0.0)
	_light(Vector3(9, 0, 0), 10.0)
	LightField.clear_cache()
	assert_gt(LightField.exposure_at(Vector3(8, 0, 0)), 0.9)


func test_a_wall_throws_shadow() -> void:
	_light(Vector3.ZERO, 10.0)
	add_child_autofree(TestStage.block(Vector3(0.2, 4, 4), Vector3(2, 0, 0)))
	await wait_physics_frames(8)
	assert_eq(LightField.exposure_at(Vector3(4, 0, 0)), 0.0)


func test_the_dark_hides() -> void:
	_prey.position = Vector3(0, 1.2, -10)
	var dark := _senses.sight_of(_prey)
	LightField.ambient = 1.0
	LightField.clear_cache()
	var lit := _senses.sight_of(_prey)
	assert_lt(dark, 0.1)
	assert_gt(lit, 0.4)
	_prey.profile = 0.5
	assert_almost_eq(_senses.sight_of(_prey), lit * 0.5, 0.01, "crouching halves it")


func test_nothing_is_seen_behind_the_back_unless_it_touches() -> void:
	LightField.ambient = 1.0
	_prey.position = Vector3(0, 1.2, 10)
	assert_eq(_senses.sight_of(_prey), 0.0)
	_prey.position = Vector3(0, 1.2, 1.2)
	assert_eq(_senses.sight_of(_prey), 1.0)


func test_noise_raises_awareness_by_nearness() -> void:
	Events.noise_made.emit(Vector3(0, 0, 12), 13.0, _prey)
	var faint := _senses.awareness
	assert_between(faint, 0.001, 0.2)
	Events.noise_made.emit(Vector3(0, 0, 2), 13.0, _prey)
	assert_gt(_senses.awareness, faint + 0.4)
	assert_eq(_senses.last_known, Vector3(0, 0, 2))


func test_own_kind_is_ignored() -> void:
	Events.noise_made.emit(Vector3(0, 0, 2), 30.0, _body)
	assert_eq(_senses.awareness, 0.0)


func test_a_hunter_gives_up_after_eight_quiet_seconds() -> void:
	watch_signals(Events)
	_senses.alert(Vector3(0, 0, 60), 1.0)
	_prey.position = Vector3(0, 1.2, 60)
	await wait_physics_frames(5)
	assert_eq(_senses.state, Senses.Awareness.HUNTING)
	await wait_physics_frames(60 * 7)
	assert_eq(_senses.state, Senses.Awareness.HUNTING)
	await wait_physics_frames(75)
	assert_eq(_senses.state, Senses.Awareness.RETURNING)
	await wait_physics_frames(60 * 11)
	assert_eq(_senses.state, Senses.Awareness.UNAWARE)
	assert_signal_emit_count(Events, "awareness_changed", 3)


func test_forgiveness_slows_detection() -> void:
	Settings.set_value(&"game.stealth_forgiveness", 1.0)
	assert_lt(Balance.detection_speed(), 0.4)
	Settings.reset()
