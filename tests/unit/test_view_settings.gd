extends TestCase
## The framing and control-size buttons: the preset table, the cycling and the
## layout. What they change is the camera and the touch layer, which no headless
## run can see.

func test_every_camera_preset_is_sane() -> void:
	assert_true(ViewSettings.CAMERA_PRESETS.size() >= 3, "at least three framings to choose from")
	for index in ViewSettings.CAMERA_PRESETS.size():
		var preset := ViewSettings.camera_preset(index)
		var height: float = preset["height"]
		var distance: float = preset["distance"]
		var fov: float = preset["fov"]
		var tracking: float = preset["tracking"]
		assert_true(height > 5.0 and height < 40.0, "height %.1f at preset %d" % [height, index])
		assert_true(distance > 8.0 and distance < 60.0, "distance %.1f at preset %d" % [distance, index])
		assert_true(fov > 20.0 and fov < 90.0, "fov %.1f at preset %d" % [fov, index])
		assert_true(tracking > 0.5 and tracking <= 1.0, "tracking %.2f at preset %d" % [tracking, index])
		assert_true(preset.has("label"), "preset %d has no label" % index)


func test_the_presets_are_ordered_from_far_to_near() -> void:
	var far := ViewSettings.camera_preset(0)
	var near := ViewSettings.camera_preset(ViewSettings.CAMERA_PRESETS.size() - 1)
	assert_true(
		float(near["fov"]) < float(far["fov"]) or float(near["distance"]) < float(far["distance"]),
		"the last preset should frame tighter than the first"
	)


func test_presets_wrap_around() -> void:
	assert_eq(String(ViewSettings.camera_preset(-1)["label"]), String(ViewSettings.camera_preset(ViewSettings.CAMERA_PRESETS.size() - 1)["label"]))
	assert_eq(String(ViewSettings.camera_preset(ViewSettings.CAMERA_PRESETS.size())["label"]), String(ViewSettings.camera_preset(0)["label"]))


func test_cycling_wraps_in_both_directions() -> void:
	assert_eq(ViewSettings.next_index(0, 3), 1)
	assert_eq(ViewSettings.next_index(2, 3), 0)
	assert_eq(ViewSettings.next_index(0, 0), 0)


func test_the_size_steps_are_ordered_and_include_the_drawn_size() -> void:
	var steps: Array = ViewSettings.SIZE_STEPS
	assert_true(steps.size() >= 3, "at least three sizes to choose from")
	for index in range(1, steps.size()):
		assert_true(float(steps[index]) > float(steps[index - 1]), "steps must grow")
	var found_one := false
	for step in steps:
		if absf(float(step) - 1.0) < 0.001:
			found_one = true
	assert_true(found_one, "one step must be exactly the size drawn by default")


func test_the_labels_say_what_is_selected() -> void:
	var settings := ViewSettings.new()
	var preset := ViewSettings.camera_preset(settings.camera_index)
	assert_true(
		settings.camera_label().contains(String(preset["label"])),
		"the label should name the preset, got %s" % settings.camera_label()
	)
	assert_true(settings.size_label().begins_with("UI"), "got %s" % settings.size_label())
	settings.free()


func test_cycling_the_camera_changes_the_label() -> void:
	var settings := ViewSettings.new()
	var before := settings.camera_label()
	settings.cycle_camera()
	assert_true(settings.camera_label() != before, "cycling must move to another preset")
	settings.free()


func test_the_buttons_fit_and_do_not_overlap() -> void:
	for area in [Vector2(1600.0, 900.0), Vector2(1280.0, 800.0)]:
		var settings := ViewSettings.new()
		settings.size = area
		settings._layout()
		var cam := settings.cam_button_rect()
		var size_button := settings.size_button_rect()
		assert_true(cam.size.x > 0.0 and cam.size.y > 0.0, "the camera button has no size")
		assert_true(cam.position.x + cam.size.x <= area.x, "the camera button runs off the right")
		assert_true(size_button.position.y + size_button.size.y <= area.y, "the size button runs off the bottom")
		assert_false(cam.intersects(size_button), "the two buttons overlap")
		settings.free()


func test_the_size_scale_grows_the_touch_controls() -> void:
	var controls := TouchControls.new()
	var plain := controls.button_radius()
	controls.size_scale = 1.7
	assert_true(
		controls.button_radius() > plain,
		"a larger size step must give a larger radius"
	)
	controls.free()
