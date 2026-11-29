extends TestCase
## Pitch geometry must stay self-consistent: a goal that does not fit between
## the touchlines, or an arc outside its own box, would break rules and AI.

func test_regulation_dimensions() -> void:
	assert_almost_eq(PitchSpec.LENGTH, 105.0)
	assert_almost_eq(PitchSpec.WIDTH, 68.0)


func test_goal_fits_between_the_touchlines() -> void:
	assert_true(PitchSpec.GOAL_WIDTH < PitchSpec.WIDTH)
	assert_true(PitchSpec.GOAL_HEIGHT > 0.0)


func test_penalty_area_is_inside_the_pitch() -> void:
	assert_true(PitchSpec.PENALTY_AREA_WIDTH < PitchSpec.WIDTH)
	assert_true(PitchSpec.PENALTY_AREA_DEPTH < PitchSpec.HALF_LENGTH)


func test_goal_area_is_smaller_than_the_penalty_area() -> void:
	assert_true(PitchSpec.GOAL_AREA_WIDTH < PitchSpec.PENALTY_AREA_WIDTH)
	assert_true(PitchSpec.GOAL_AREA_DEPTH < PitchSpec.PENALTY_AREA_DEPTH)
	assert_true(PitchSpec.GOAL_AREA_WIDTH > PitchSpec.GOAL_WIDTH)


func test_penalty_arc_actually_leaves_the_box() -> void:
	# If the spot were further from the edge than the arc radius, the visible
	# arc would be a full semicircle and the markings would be wrong.
	assert_true(PitchSpec.PENALTY_SPOT + PitchSpec.CENTER_CIRCLE_RADIUS > PitchSpec.PENALTY_AREA_DEPTH)


func test_centre_circle_fits() -> void:
	assert_true(PitchSpec.CENTER_CIRCLE_RADIUS < PitchSpec.HALF_WIDTH)
	assert_true(PitchSpec.CENTER_CIRCLE_RADIUS < PitchSpec.HALF_LENGTH)


func test_inside_pitch_checks() -> void:
	assert_true(PitchSpec.is_inside_pitch(Vector3.ZERO))
	assert_true(PitchSpec.is_inside_pitch(Vector3(PitchSpec.HALF_LENGTH, 0.0, 0.0)))
	assert_false(PitchSpec.is_inside_pitch(Vector3(PitchSpec.HALF_LENGTH + 1.0, 0.0, 0.0)))
	assert_true(PitchSpec.is_inside_pitch(Vector3(PitchSpec.HALF_LENGTH + 1.0, 0.0, 0.0), 2.0))


func test_kickoff_offsets_mirror_between_teams() -> void:
	var home := PitchSpec.kickoff_offset(Vector2(-0.12, 0.25), 1.0)
	var away := PitchSpec.kickoff_offset(Vector2(-0.12, 0.25), -1.0)
	assert_almost_eq(home.x, -away.x)
	assert_almost_eq(home.z, away.z)


func test_goal_centres_are_on_the_goal_lines() -> void:
	assert_almost_eq(PitchSpec.goal_center(1.0).x, PitchSpec.HALF_LENGTH)
	assert_almost_eq(PitchSpec.goal_center(-1.0).x, -PitchSpec.HALF_LENGTH)
