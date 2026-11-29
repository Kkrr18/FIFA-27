extends TestCase
## Passes and shots: power, loft, aim and spin.

func test_a_charged_shot_is_harder_than_a_tap() -> void:
	var tap := KickModel.shot_power(0.1, 0.7)
	var charged := KickModel.shot_power(1.0, 0.7)
	# Quality takes the edge off the ceiling: a good but not perfect striker
	# does not quite reach the maximum, which is why this is a range.
	assert_true(charged > 25.0, "a full charge should be near the top, got %.2f" % charged)
	assert_true(charged <= KickModel.MAX_SHOT_POWER + 0.001)
	assert_true(tap < charged)
	assert_true(tap >= KickModel.MIN_SHOT_POWER - 0.001)


func test_shot_power_stays_inside_its_bounds() -> void:
	for charge in [0.0, 0.25, 0.5, 1.0, 2.0]:
		for quality in [0.0, 0.5, 1.0]:
			var power := KickModel.shot_power(charge, quality)
			assert_true(
				power >= KickModel.MIN_SHOT_POWER - 0.001 and power <= KickModel.MAX_SHOT_POWER + 0.001,
				"power %.2f out of bounds" % power
			)


func test_a_better_striker_gets_more_from_the_same_charge() -> void:
	var poor := KickModel.shot_power(0.6, 0.2)
	var good := KickModel.shot_power(0.6, 0.95)
	assert_true(good > poor)


func test_a_long_pass_is_harder_than_a_short_one() -> void:
	var short_pass := KickModel.pass_power(0.0, 0.75)
	var long_pass := KickModel.pass_power(1.0, 0.75)
	assert_almost_eq(short_pass, KickModel.MIN_PASS_POWER, 0.001)
	assert_true(long_pass > 20.0, "a held pass should be near the top, got %.2f" % long_pass)
	assert_true(long_pass <= KickModel.MAX_PASS_POWER + 0.001)
	assert_true(long_pass > short_pass)
	assert_true(long_pass < KickModel.MAX_SHOT_POWER, "a pass is never as hard as a full shot")


func test_a_long_pass_is_lifted_more_than_a_short_one() -> void:
	assert_true(KickModel.pass_loft(1.0, 0.75) > KickModel.pass_loft(0.0, 0.75))
	assert_true(KickModel.pass_loft(1.0, 0.75) <= KickModel.MAX_PASS_LOFT + 0.001)


func test_the_shot_loft_grows_with_the_charge() -> void:
	assert_true(KickModel.shot_loft(1.0, 0.7) > KickModel.shot_loft(0.0, 0.7))


func test_a_perfect_player_never_misses_the_aim() -> void:
	assert_almost_eq(KickModel.aim_error(1.0, 7), 0.0, 0.0001)


func test_aim_error_is_bounded_and_repeatable() -> void:
	var first := KickModel.aim_error(0.3, 42)
	var second := KickModel.aim_error(0.3, 42)
	assert_almost_eq(first, second, 0.000001, "the same seed must give the same error")
	assert_true(absf(first) <= KickModel.MAX_AIM_ERROR)
	for seed in [1, 2, 3, 99, 12345]:
		assert_true(absf(KickModel.aim_error(0.0, seed)) <= KickModel.MAX_AIM_ERROR)


func test_noise_stays_between_zero_and_one() -> void:
	for seed in [0, 1, 2, 3, 5, 8, 13, 21, 40000]:
		var value := KickModel.noise01(seed)
		assert_true(value >= 0.0 and value < 1.0, "noise %.4f at seed %d" % [value, seed])


func test_the_aim_turns_by_the_error() -> void:
	var facing := Vector3(0.0, 0.0, -1.0)
	var straight := KickModel.aimed_direction(facing, 0.0)
	assert_vector_almost_eq(straight, facing, 0.001)
	assert_almost_eq(straight.length(), 1.0, 0.001)

	var turned := KickModel.aimed_direction(facing, 0.2)
	assert_almost_eq(turned.length(), 1.0, 0.001)
	assert_almost_eq(turned.angle_to(facing), 0.2, 0.001)


func test_a_zero_aim_falls_back_to_forward() -> void:
	assert_vector_almost_eq(KickModel.aimed_direction(Vector3.ZERO, 0.0), Vector3.FORWARD, 0.001)


func test_running_across_the_ball_puts_spin_on_it() -> void:
	var right := KickModel.lateral_spin(5.0, 0.7)
	var left := KickModel.lateral_spin(-5.0, 0.7)
	assert_true(right.y > 0.0, "running right spins the ball about the up axis")
	assert_true(left.y < right.y or left.y < 0.0, "the other way round reverses the spin")
	assert_true(right.length() <= KickModel.MAX_SPIN + 0.001)
	assert_vector_almost_eq(KickModel.lateral_spin(0.0, 0.7), Vector3.ZERO, 0.001)


func test_a_better_striker_puts_less_accidental_spin_on_the_ball() -> void:
	var poor := KickModel.lateral_spin(6.0, 0.1).length()
	var good := KickModel.lateral_spin(6.0, 1.0).length()
	assert_true(good < poor)
