extends TestCase
## Locomotion model: acceleration, braking, turning cost.

const STEP := 1.0 / 60.0


func test_accelerates_from_rest_to_top_speed() -> void:
	var model := MotionModel.new()
	var velocity := Vector3.ZERO
	# One second at 14 m/s^2 is more than enough to reach 8.2 m/s.
	for i in range(60):
		velocity = model.step(velocity, Vector3.FORWARD, model.max_speed, STEP)
	assert_almost_eq(_planar(velocity), model.max_speed, 0.01)


func test_first_step_is_limited_by_acceleration() -> void:
	var model := MotionModel.new()
	var velocity := model.step(Vector3.ZERO, Vector3.FORWARD, model.max_speed, STEP)
	assert_almost_eq(velocity.length(), model.acceleration * STEP, 0.001)


func test_never_exceeds_max_speed() -> void:
	var model := MotionModel.new()
	var velocity := Vector3.ZERO
	for i in range(600):
		velocity = model.step(velocity, Vector3.FORWARD, 50.0, STEP)
	assert_almost_eq(_planar(velocity), model.max_speed, 0.01)


func test_brakes_to_rest_without_input() -> void:
	var model := MotionModel.new()
	var velocity := Vector3(8.0, 0.0, 0.0)
	for i in range(60):
		velocity = model.step(velocity, Vector3.ZERO, model.max_speed, STEP)
	assert_almost_eq(_planar(velocity), 0.0, 0.0001)


func test_straight_line_keeps_full_speed() -> void:
	var model := MotionModel.new()
	var scale := model.speed_scale(Vector3(8.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0))
	assert_almost_eq(scale, 1.0)


func test_turning_around_costs_the_full_penalty() -> void:
	var model := MotionModel.new()
	var scale := model.speed_scale(Vector3(8.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0))
	assert_almost_eq(scale, 1.0 - model.turn_penalty)


func test_standing_player_turns_for_free() -> void:
	var model := MotionModel.new()
	var scale := model.speed_scale(Vector3(0.1, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0))
	assert_almost_eq(scale, 1.0)


func test_vertical_velocity_is_preserved() -> void:
	var model := MotionModel.new()
	var velocity := model.step(Vector3(0.0, -3.0, 0.0), Vector3.FORWARD, model.max_speed, STEP)
	assert_almost_eq(velocity.y, -3.0)


func test_zero_delta_changes_nothing() -> void:
	var model := MotionModel.new()
	var velocity := Vector3(4.0, 0.0, 2.0)
	assert_vector_almost_eq(model.step(velocity, Vector3.FORWARD, model.max_speed, 0.0), velocity)


func test_half_throttle_halves_the_target_speed() -> void:
	var model := MotionModel.new()
	var velocity := Vector3.ZERO
	for i in range(120):
		velocity = model.step(velocity, Vector3.FORWARD * 0.5, model.max_speed, STEP)
	assert_almost_eq(_planar(velocity), model.max_speed * 0.5, 0.05)


func _planar(velocity: Vector3) -> float:
	return Vector3(velocity.x, 0.0, velocity.z).length()
