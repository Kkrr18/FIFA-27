extends TestCase
## Ball aerodynamics and kick construction.

func test_drag_opposes_velocity() -> void:
	var velocity := Vector3(15.0, 4.0, -3.0)
	var force := BallPhysics.drag_force(velocity)
	assert_true(force.dot(velocity) < 0.0, "drag must push against the direction of travel")


func test_drag_is_zero_at_rest() -> void:
	assert_vector_almost_eq(BallPhysics.drag_force(Vector3.ZERO), Vector3.ZERO)


func test_drag_grows_with_the_square_of_speed() -> void:
	var slow := BallPhysics.drag_force(Vector3(10.0, 0.0, 0.0)).length()
	var fast := BallPhysics.drag_force(Vector3(20.0, 0.0, 0.0)).length()
	assert_almost_eq(fast / slow, 4.0, 0.02)


func test_magnus_is_perpendicular_to_velocity_and_spin() -> void:
	var velocity := Vector3(0.0, 0.0, -25.0)
	var spin := Vector3(0.0, 100.0, 0.0)
	var force := BallPhysics.magnus_force(velocity, spin)
	assert_true(force.length() > 0.0, "a spinning ball must be pushed sideways")
	assert_almost_eq(force.dot(velocity), 0.0, 0.001)
	assert_almost_eq(force.dot(spin), 0.0, 0.001)


func test_magnus_needs_spin() -> void:
	assert_vector_almost_eq(BallPhysics.magnus_force(Vector3(0.0, 0.0, -25.0), Vector3.ZERO), Vector3.ZERO)


func test_flat_kick_stays_on_the_grass() -> void:
	var velocity := BallPhysics.kick_velocity(Vector3(1.0, 0.0, 0.0), 20.0, 0.0)
	assert_almost_eq(velocity.length(), 20.0)
	assert_almost_eq(velocity.x, 20.0)
	assert_almost_eq(velocity.y, 0.0)


func test_kick_follows_the_aim() -> void:
	var velocity := BallPhysics.kick_velocity(Vector3(0.0, 0.0, -1.0), 10.0)
	assert_almost_eq(velocity.z, -10.0)


func test_vertical_aim_is_flattened() -> void:
	var velocity := BallPhysics.kick_velocity(Vector3(0.0, 5.0, -1.0), 10.0, 0.0)
	assert_almost_eq(velocity.y, 0.0)
	assert_almost_eq(velocity.length(), 10.0)


func test_loft_raises_the_ball() -> void:
	var velocity := BallPhysics.kick_velocity(Vector3(0.0, 0.0, -1.0), 10.0, PI / 6.0)
	assert_almost_eq(velocity.y, 5.0, 0.01)


func test_dropped_ball_landing_time() -> void:
	# t = sqrt(2h/g) for a drop from one metre.
	var expected := sqrt(2.0 * 1.0 / BallPhysics.GRAVITY)
	assert_almost_eq(BallPhysics.time_to_ground(1.0, 0.0), expected, 0.01)


func test_launched_ball_landing_time() -> void:
	var expected := 2.0 * 10.0 / BallPhysics.GRAVITY
	assert_almost_eq(BallPhysics.time_to_ground(0.0, 10.0), expected, 0.01)



func test_rolling_resistance_only_acts_on_the_ground() -> void:
	assert_vector_almost_eq(BallPhysics.rolling_force(Vector3(5.0, 0.0, 0.0), false), Vector3.ZERO, 0.0001)


func test_rolling_resistance_opposes_the_roll() -> void:
	var force := BallPhysics.rolling_force(Vector3(5.0, 0.0, 0.0), true)
	assert_true(force.x < 0.0, "the force must oppose the direction of travel")
	assert_almost_eq(force.y, 0.0, 0.0001)
	assert_almost_eq(force.z, 0.0, 0.0001)


func test_rolling_resistance_grows_with_speed() -> void:
	var slow := BallPhysics.rolling_force(Vector3(2.0, 0.0, 0.0), true).length()
	var fast := BallPhysics.rolling_force(Vector3(8.0, 0.0, 0.0), true).length()
	assert_true(fast > slow)


func test_a_ball_at_rest_is_not_pushed_by_rolling_resistance() -> void:
	assert_vector_almost_eq(BallPhysics.rolling_force(Vector3.ZERO, true), Vector3.ZERO, 0.0001)


func test_planar_drops_the_height() -> void:
	assert_vector_almost_eq(BallPhysics.planar(Vector3(1.0, 7.0, -2.0)), Vector3(1.0, 0.0, -2.0), 0.0001)
