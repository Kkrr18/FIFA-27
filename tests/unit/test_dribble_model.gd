extends TestCase
## Carrying the ball: where it is aimed, how hard it is touched, and that it is
## never glued to the feet.

const SPRINT := 8.2


func test_the_ball_is_carried_further_ahead_at_speed() -> void:
	var at_rest := DribbleModel.lead_distance(0.0, SPRINT)
	var at_sprint := DribbleModel.lead_distance(SPRINT, SPRINT)
	assert_almost_eq(at_rest, DribbleModel.LEAD_AT_REST, 0.001)
	assert_almost_eq(at_sprint, DribbleModel.LEAD_AT_SPRINT, 0.001)
	assert_true(at_sprint > at_rest, "a sprinter carries the ball further ahead")


func test_the_carry_point_is_in_front_of_the_player() -> void:
	var player := Vector3(10.0, 0.0, -5.0)
	var facing := Vector3(0.0, 0.0, -1.0)
	var target := DribbleModel.target_position(player, facing, 5.4, SPRINT)
	assert_true(target.z < player.z, "the target is in front, which is -Z")
	assert_almost_eq(target.x, player.x, 0.001)


func test_the_carry_point_follows_a_change_of_direction() -> void:
	var player := Vector3.ZERO
	var forward_target := DribbleModel.target_position(player, Vector3(0.0, 0.0, -1.0), 5.4, SPRINT)
	var side_target := DribbleModel.target_position(player, Vector3(1.0, 0.0, 0.0), 5.4, SPRINT)
	assert_true(forward_target.z < -0.5)
	assert_true(side_target.x > 0.5)

	# A ball sitting at the old target is pulled toward the new one.
	var ball_velocity := Vector3(0.0, 0.0, -5.4)
	var desired := DribbleModel.carry_velocity(forward_target, player, Vector3.ZERO, Vector3(1.0, 0.0, 0.0), SPRINT)
	assert_true(desired.x > 0.0, "the correction pushes the ball onto the new line")
	assert_true(desired.length() <= DribbleModel.MAX_SPEED + 0.001)


func test_the_correction_is_capped() -> void:
	# A ball ten metres away must not be yanked back at sixty metres a second.
	var far_ball := Vector3(0.0, 0.11, -10.0)
	var desired := DribbleModel.carry_velocity(far_ball, Vector3.ZERO, Vector3.ZERO, Vector3(0.0, 0.0, -1.0), SPRINT)
	assert_true(desired.length() <= DribbleModel.MAX_SPEED + 0.001, "got %s" % str(desired))
	assert_true(desired.z > 0.0, "the ball behind is pulled back toward the player, but slowly")


func test_a_touch_moves_the_ball_part_of_the_way() -> void:
	var slow_ball := Vector3.ZERO
	var desired := Vector3(6.0, 0.0, 0.0)
	var impulse := DribbleModel.touch_impulse(slow_ball, desired)
	var resulting_speed := impulse.length() / BallPhysics.MASS
	assert_almost_eq(resulting_speed, 6.0 * DribbleModel.TOUCH_GAIN, 0.001)
	assert_true(DribbleModel.TOUCH_GAIN < 1.0, "one touch never takes the ball all the way")


func test_faster_players_touch_less_often() -> void:
	assert_almost_eq(
		DribbleModel.touch_interval(0.0, SPRINT), DribbleModel.INTERVAL_AT_REST, 0.001
	)
	assert_almost_eq(
		DribbleModel.touch_interval(SPRINT, SPRINT), DribbleModel.INTERVAL_AT_SPRINT, 0.001
	)
	assert_true(
		DribbleModel.touch_interval(SPRINT, SPRINT) < DribbleModel.touch_interval(0.0, SPRINT)
	)


func test_a_touch_needs_reach_and_drift() -> void:
	assert_true(DribbleModel.needs_touch(0.6, 0.5), "within reach and drifted")
	assert_false(DribbleModel.needs_touch(0.6, 0.05), "within reach but already in place")
	assert_false(DribbleModel.needs_touch(4.0, 0.5), "drifted but out of reach")


func test_running_with_the_ball_keeps_it_under_control() -> void:
	var result := _simulate_carry(5.4, 4.0)
	assert_true(int(result["touches"]) >= 2, "expected several touches, got %d" % int(result["touches"]))
	assert_true(
		float(result["max_distance"]) <= 4.0,
		"the ball ran %.2f m away" % float(result["max_distance"])
	)
	assert_true(
		float(result["max_distance"]) >= 0.3,
		"the ball never left the feet (%.2f m): it would be glued" % float(result["max_distance"])
	)
	assert_true(bool(result["stayed_ahead"]), "the ball ended up behind the player")


func test_walking_carries_the_ball_and_sprinting_carries_it_further() -> void:
	var walking := _simulate_carry(2.0, 4.0)
	var sprinting := _simulate_carry(SPRINT, 4.0)
	assert_true(bool(walking["stayed_ahead"]), "a walking player keeps the ball in front")
	assert_true(bool(sprinting["stayed_ahead"]), "a sprinting player keeps the ball in front")
	assert_true(
		float(sprinting["max_distance"]) > float(walking["max_distance"]),
		"the ball must be carried further at speed"
	)


## One player running straight, one ball, touches applied exactly as
## BallInteraction does — but with no scene tree, so the numbers are the only
## thing under test.
func _simulate_carry(speed: float, seconds: float) -> Dictionary:
	var step := 1.0 / 60.0
	var facing := Vector3(0.0, 0.0, -1.0)
	var player := Vector3.ZERO
	var player_velocity := facing * speed
	var ball_position := Vector3(0.0, BallPhysics.RADIUS, 0.0)
	var ball_velocity := player_velocity
	var timer := 0.0
	var touches := 0
	var max_distance := 0.0
	var stayed_ahead := true

	for frame in int(seconds / step):
		player += player_velocity * step
		# The ball rolls on grass and slows down: without this the simulation
		# lets the ball escape and blames the model for it.
		ball_velocity *= exp(-BallPhysics.DEFAULT_ROLLING_RESISTANCE * step)
		ball_position += ball_velocity * step
		timer = maxf(timer - step, 0.0)

		var distance := player.distance_to(ball_position)
		var target := DribbleModel.target_position(player, facing, speed, SPRINT)
		var drift := DribbleModel.drift(ball_position, target)

		if timer <= 0.0 and DribbleModel.needs_touch(distance, drift):
			var desired := DribbleModel.carry_velocity(ball_position, player, player_velocity, facing, SPRINT)
			ball_velocity += DribbleModel.touch_impulse(ball_velocity, desired) / BallPhysics.MASS
			timer = DribbleModel.touch_interval(speed, SPRINT)
			touches += 1

		max_distance = maxf(max_distance, distance)
		var to_ball := BallPhysics.planar(ball_position - player)
		if to_ball.length_squared() > 0.01 and to_ball.normalized().dot(facing) < -0.2:
			stayed_ahead = false

	return {"touches": touches, "max_distance": max_distance, "stayed_ahead": stayed_ahead}
