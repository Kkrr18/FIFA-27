extends TestCase
## Goal detection: plane crossing, mouth limits, tunnelling.

func test_ball_crossing_the_away_goal() -> void:
	var previous := Vector3(PitchSpec.HALF_LENGTH - 0.5, 0.5, 0.0)
	var current := Vector3(PitchSpec.HALF_LENGTH + 0.5, 0.5, 0.0)
	assert_eq(GoalLine.crossing(previous, current), GoalLine.AWAY_GOAL)


func test_ball_crossing_the_home_goal() -> void:
	var previous := Vector3(-PitchSpec.HALF_LENGTH + 0.5, 0.5, 0.0)
	var current := Vector3(-PitchSpec.HALF_LENGTH - 0.5, 0.5, 0.0)
	assert_eq(GoalLine.crossing(previous, current), GoalLine.HOME_GOAL)


func test_ball_wide_of_the_post_is_not_a_goal() -> void:
	var z := PitchSpec.HALF_GOAL_WIDTH + 0.5
	assert_eq(
		GoalLine.crossing(Vector3(52.0, 0.5, z), Vector3(53.5, 0.5, z)),
		GoalLine.NO_GOAL
	)


func test_ball_over_the_bar_is_not_a_goal() -> void:
	var y := PitchSpec.GOAL_HEIGHT + 0.5
	assert_eq(
		GoalLine.crossing(Vector3(52.0, y, 0.0), Vector3(53.5, y, 0.0)),
		GoalLine.NO_GOAL
	)


func test_ball_short_of_the_line_is_not_a_goal() -> void:
	assert_eq(
		GoalLine.crossing(Vector3(40.0, 0.5, 0.0), Vector3(45.0, 0.5, 0.0)),
		GoalLine.NO_GOAL
	)


func test_ball_moving_away_from_the_goal_is_not_a_goal() -> void:
	assert_eq(
		GoalLine.crossing(Vector3(53.5, 0.5, 0.0), Vector3(52.0, 0.5, 0.0)),
		GoalLine.NO_GOAL
	)


func test_a_fast_ball_cannot_tunnel_through_the_goal_line() -> void:
	# 30 m/s at 60 Hz covers half a metre per step; a single-sample test misses
	# this entirely, which is why goal detection works on the path.
	assert_eq(
		GoalLine.crossing(Vector3(50.0, 0.3, 1.0), Vector3(55.0, 0.3, 1.0)),
		GoalLine.AWAY_GOAL
	)


func test_ball_must_fully_cross_the_line() -> void:
	# Sitting on the line with the centre still short is not a goal yet.
	var on_line := Vector3(PitchSpec.HALF_LENGTH + BallPhysics.RADIUS * 0.4, 0.3, 0.0)
	assert_eq(GoalLine.crossing(Vector3(50.0, 0.3, 0.0), on_line), GoalLine.NO_GOAL)
