extends TestCase
## The pure half of the animation controller: lean and smoothing.

func test_lean_is_neutral_at_rest() -> void:
	assert_almost_eq(AnimationController.compute_lean(0.0, 8.2, 0.0, 5.0), 0.0)


func test_lean_reaches_maximum_at_top_speed() -> void:
	assert_almost_eq(AnimationController.compute_lean(8.2, 8.2, 0.0, 5.0), -5.0)


func test_lean_is_forward_while_running() -> void:
	# Negative leans forward, because the body faces -Z.
	assert_true(AnimationController.compute_lean(4.0, 8.2, 0.0, 5.0) < 0.0)


func test_accelerating_leans_further_forward() -> void:
	var cruising := AnimationController.compute_lean(4.0, 8.2, 0.0, 5.0)
	var accelerating := AnimationController.compute_lean(4.0, 8.2, 20.0, 5.0)
	assert_true(accelerating < cruising)


func test_braking_tips_the_body_back() -> void:
	var cruising := AnimationController.compute_lean(4.0, 8.2, 0.0, 5.0)
	var braking := AnimationController.compute_lean(4.0, 8.2, -20.0, 5.0)
	assert_true(braking > cruising)


func test_lean_never_exceeds_its_budget() -> void:
	for speed in [0.0, 2.0, 8.2, 50.0]:
		for acceleration in [-200.0, -20.0, 0.0, 20.0, 200.0]:
			var lean := AnimationController.compute_lean(speed, 8.2, acceleration, 5.0)
			assert_true(absf(lean) <= 7.0, "lean %.2f out of range at v=%.1f a=%.1f" % [lean, speed, acceleration])


func test_smoothing_is_frame_rate_independent() -> void:
	var rate := 12.0
	var one_step := AnimationController.smoothing(rate, 1.0 / 30.0)
	var half_step := AnimationController.smoothing(rate, 1.0 / 60.0)
	var two_half_steps := 1.0 - (1.0 - half_step) * (1.0 - half_step)
	assert_almost_eq(two_half_steps, one_step, 0.0001)


func test_planar_speed_ignores_height() -> void:
	assert_almost_eq(AnimationController.planar_speed(Vector3(3.0, -5.0, 4.0)), 5.0)
