extends TestCase
## The on-screen controls: layout geometry and safe action writing.
##
## The drawing itself needs a rendered frame, which no headless run provides, so
## what is checked here is the geometry the drawing uses and the fact that a
## touch write never errors on an action that is not registered.

const PHONE := Vector2(844.0, 390.0)
const TABLET := Vector2(1024.0, 768.0)


func test_controls_are_off_without_a_touchscreen() -> void:
	var controls := TouchControls.new()
	assert_false(controls.is_active(), "controls must stay hidden when there is no touchscreen")
	controls.free()


func test_layout_fits_the_screen() -> void:
	for area in [PHONE, TABLET]:
		var controls := TouchControls.new()
		controls.size = area
		controls._layout()

		var stick := controls.stick_center()
		var stick_radius := controls.stick_radius()
		var button_radius := controls.button_radius()
		assert_true(stick.x > 0.0 and stick.x < area.x, "stick x inside the screen")
		assert_true(stick.y > 0.0 and stick.y < area.y, "stick y inside the screen")
		assert_true(
			stick.x - stick_radius >= 0.0,
			"the stick is cut off on the left at %s" % area
		)
		assert_true(
			stick.y + stick_radius <= area.y,
			"the stick is cut off at the bottom at %s" % area
		)

		var centers := controls.button_centers()
		assert_eq(centers.size(), TouchControls.BUTTON_ACTIONS.size())
		for center in centers:
			assert_true(center.x + button_radius <= area.x, "button cut off on the right")
			assert_true(center.y - button_radius >= 0.0, "button cut off at the top")
			assert_true(
				center.distance_to(stick) > stick_radius + button_radius,
				"buttons overlap the stick"
			)

		controls.free()


func test_controls_are_at_least_their_screen_size() -> void:
	# Sizes are given in screen pixels and converted into design units. Outside
	# a window the conversion is 1:1, so anything smaller would mean the
	# conversion shrank the controls — exactly what made them hard to hit.
	var controls := TouchControls.new()
	controls.size = PHONE
	controls._layout()
	assert_true(
		controls.stick_radius() >= TouchControls.STICK_RADIUS_PX,
		"the stick shrank to %.1f px" % controls.stick_radius()
	)
	assert_true(
		controls.button_radius() >= TouchControls.BUTTON_RADIUS_PX,
		"the button shrank to %.1f px" % controls.button_radius()
	)
	assert_true(controls.button_radius() >= 36.0, "a button must be at least 36 px to hit")
	controls.free()


func test_buttons_do_not_overlap_each_other() -> void:
	var controls := TouchControls.new()
	controls.size = PHONE
	controls._layout()
	var centers := controls.button_centers()
	var radius := controls.button_radius()
	for first in centers.size():
		for second in range(first + 1, centers.size()):
			assert_true(
				centers[first].distance_to(centers[second]) > radius * 2.0,
				"buttons %d and %d overlap" % [first, second]
			)
	controls.free()


func test_every_button_drives_an_action_the_game_reads() -> void:
	# The touch layer is only useful if it writes actions gameplay already
	# reads; a typo here would be a button that does nothing.
	var known: Array[StringName] = [
		&"move_forward", &"move_back", &"move_left", &"move_right",
		&"sprint", &"shoot", &"pass", &"switch_player",
	]
	for action in TouchControls.BUTTON_ACTIONS:
		assert_true(known.has(action), "'%s' is not an action the game reads" % action)


func test_writing_an_action_that_does_not_exist_is_ignored() -> void:
	# Outside the game the actions are not registered yet; a touch must not be
	# an engine error.
	TouchControls._set_action(&"not_an_action", 1.0)
	TouchControls._set_action(&"not_an_action", 0.0)
	assert_false(TouchControls.is_action_held(&"not_an_action"))
