extends TestCase
## The first touch: how much of an arriving ball survives it.

func test_a_faster_ball_is_harder_to_control() -> void:
	var slow := ReceptionModel.absorb_factor(6.0, 0.8, 0.0)
	var fast := ReceptionModel.absorb_factor(24.0, 0.8, 0.0)
	assert_true(fast < slow, "a hard ball keeps more of its speed")
	assert_true(fast >= 0.0)


func test_a_better_player_absorbs_more() -> void:
	var poor := ReceptionModel.absorb_factor(12.0, 0.4, 0.0)
	var good := ReceptionModel.absorb_factor(12.0, 0.95, 0.0)
	assert_true(good > poor)


func test_a_high_ball_is_harder_to_control_than_one_at_the_feet() -> void:
	var low := ReceptionModel.absorb_factor(12.0, 0.8, 0.2)
	var high := ReceptionModel.absorb_factor(12.0, 0.8, 1.4)
	assert_true(high < low, "a chest-high ball is not trapped as cleanly")


func test_absorb_is_always_a_fraction() -> void:
	for speed in [0.0, 5.0, 20.0, 60.0]:
		for quality in [0.0, 0.5, 1.0]:
			for height in [0.0, 1.5]:
				var absorb := ReceptionModel.absorb_factor(speed, quality, height)
				assert_true(
					absorb >= 0.0 and absorb <= ReceptionModel.MAX_ABSORB,
					"absorb %.3f out of range at v=%.1f q=%.1f h=%.1f" % [absorb, speed, quality, height]
				)


func test_a_pass_is_killed_rather_than_deflected() -> void:
	var incoming := Vector3(0.0, 1.0, -18.0)
	var controlled := ReceptionModel.controlled_velocity(incoming, Vector3.ZERO, 0.8, 0.0)
	assert_true(
		controlled.length() < incoming.length() * 0.6,
		"the touch must take most of the speed away, kept %.2f of %.2f" % [
			controlled.length(), incoming.length()
		]
	)
	assert_true(controlled.z < 0.0, "the ball keeps travelling the way it was going")
	assert_almost_eq(
		controlled.y, incoming.y * ReceptionModel.VERTICAL_KEEP, 0.001, "the bounce is damped"
	)


func test_a_running_receiver_takes_the_ball_with_them() -> void:
	var incoming := Vector3(0.0, 0.5, -16.0)
	var standing := ReceptionModel.controlled_velocity(incoming, Vector3.ZERO, 0.8, 0.0)
	var running := ReceptionModel.controlled_velocity(incoming, Vector3(4.0, 0.0, 0.0), 0.8, 0.0)
	assert_true(running.x > standing.x, "the ball is pulled onto the receiver's line")
	assert_true(running.x > 0.5, "the ball should leave with the running player")


func test_a_slow_ball_is_left_to_the_carry_touch() -> void:
	# Below the receive threshold the ball is simply dribbled, so the first
	# touch does not fight the carry model.
	assert_true(ReceptionModel.RECEIVE_MIN_SPEED > 0.0)
	assert_true(ReceptionModel.RECEIVE_MIN_SPEED < 5.0)


func test_a_pass_arriving_is_approaching_and_a_strike_is_not() -> void:
	var player := Vector3.ZERO
	var ball := Vector3(0.0, BallPhysics.RADIUS, -0.7)
	# Coming back toward the player.
	assert_true(ReceptionModel.is_approaching(Vector3(0.0, 0.0, 15.0), ball, player))
	# Leaving the foot: same speed, opposite direction.
	assert_false(ReceptionModel.is_approaching(Vector3(0.0, 0.0, -15.0), ball, player))
	# Crossing in front of the player is neither.
	assert_false(ReceptionModel.is_approaching(Vector3(15.0, 0.0, 0.0), ball, player))
	# Ball and player at the same point says nothing: there is no direction.
	assert_false(ReceptionModel.is_approaching(Vector3(0.0, 0.0, 15.0), player, player))
	assert_false(ReceptionModel.is_approaching(Vector3.ZERO, ball, player))


func test_control_range_is_the_strike_reach() -> void:
	assert_true(ReceptionModel.can_control(0.5, 1.35))
	assert_false(ReceptionModel.can_control(2.0, 1.35))
