extends GutTest

const TICK := 0.1


func test_an_ordinary_player_keeps_to_the_way() -> void:
	var manner := AutopilotManner.new(&"")
	assert_false(manner.is_asked())
	assert_false(manner.is_asleep(TICK))
	assert_eq(manner.bend(Vector3.FORWARD, 1000.0), Vector3.FORWARD)


func test_a_strayer_leaves_the_way_and_comes_back() -> void:
	var manner := AutopilotManner.new(&"strayer")
	assert_eq(manner.bend(Vector3.FORWARD, TICK), Vector3.FORWARD)
	assert_almost_eq(manner.bend(Vector3.FORWARD, 26.0).dot(Vector3.FORWARD), 0.0, 0.01)
	manner.bend(Vector3.FORWARD, 12.0)
	assert_eq(manner.bend(Vector3.FORWARD, TICK), Vector3.FORWARD)


func test_a_sleeper_lets_a_request_pass_and_wakes_up() -> void:
	var manner := AutopilotManner.new(&"sleeper")
	assert_false(manner.is_asleep(TICK))
	assert_true(manner.is_asked())
	assert_true(manner.is_asleep(TICK))
	assert_false(manner.is_asleep(60.0))
