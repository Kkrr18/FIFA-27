extends TestCase
## Gait data and the clips generated from it — including the no-sliding
## invariant that makes the legs match the ground.

const TRACK_ROOT := "Character/Skeleton"


func test_four_gaits_in_order() -> void:
	var gaits := HumanoidGait.default_gaits()
	assert_eq(gaits.size(), 4)
	assert_eq(gaits[0].id, &"idle")
	assert_eq(gaits[1].id, &"walk")
	assert_eq(gaits[2].id, &"run")
	assert_eq(gaits[3].id, &"sprint")


func test_gaits_are_ordered_by_speed() -> void:
	var gaits := HumanoidGait.default_gaits()
	for index in range(1, gaits.size()):
		assert_true(gaits[index].speed > gaits[index - 1].speed, "gait %d is not faster" % index)


func test_stride_divided_by_cycle_equals_speed() -> void:
	# This is what stops the feet from skating: a clip playing at its authored
	# cadence advances the character exactly its stride.
	for gait in HumanoidGait.default_gaits():
		assert_almost_eq(gait.stride / gait.cycle, gait.speed, 0.001, String(gait.id))


func test_idle_has_no_stride() -> void:
	var idle := HumanoidGait.default_gaits()[0]
	assert_almost_eq(idle.speed, 0.0)
	assert_almost_eq(idle.stride, 0.0)
	assert_true(idle.cycle > 1.0, "idle should breathe slowly")


func test_blending_between_gaits_stays_near_the_ground() -> void:
	var gaits := HumanoidGait.default_gaits()
	for index in range(1, gaits.size()):
		for step in range(1, 10):
			var weight := float(step) / 10.0
			var error := HumanoidAnimation.blend_stride_error(gaits[index - 1], gaits[index], weight)
			assert_true(
				error < 0.12,
				"%s -> %s at %.1f slides %.1f%%" % [gaits[index - 1].id, gaits[index].id, weight, error * 100.0]
			)


func test_library_has_one_clip_per_gait() -> void:
	var gaits := HumanoidGait.default_gaits()
	var library := HumanoidAnimation.build_library(gaits, TRACK_ROOT)
	assert_eq(
		library.get_animation_list().size(),
		gaits.size() + HumanoidAnimation.ACTION_CLIPS.size(),
		"the library holds the gaits and the action clips"
	)
	for gait in gaits:
		assert_true(library.has_animation(StringName(String(gait.id))), "missing clip %s" % gait.id)
	for action in HumanoidAnimation.ACTION_CLIPS:
		assert_true(library.has_animation(StringName(String(action))), "missing action %s" % action)


func test_clips_loop_and_match_their_cycle() -> void:
	for gait in HumanoidGait.default_gaits():
		var clip := HumanoidAnimation.build_clip(gait, TRACK_ROOT)
		assert_eq(clip.loop_mode, Animation.LOOP_LINEAR)
		assert_almost_eq(clip.length, gait.cycle, 0.0001, String(gait.id))
		assert_true(clip.get_track_count() > HumanoidAnimation.ANIMATED_BONES.size(), "expected one track per bone plus the bob")


func test_track_paths_point_at_the_skeleton() -> void:
	var clip := HumanoidAnimation.build_clip(HumanoidGait.default_gaits()[2], TRACK_ROOT)
	var found_leg := false
	var found_bob := false
	for track in clip.get_track_count():
		var path := clip.track_get_path(track)
		assert_true(String(path).begins_with(TRACK_ROOT + ":"), "track %d points at %s" % [track, path])
		# Exactly one subname — the bone. The channel comes from the track type;
		# a second subname makes the mixer drop the track entirely.
		assert_eq(path.get_subname_count(), 1, "track %d must name one bone and no property" % track)
		var bone := String(path.get_subname(0))
		if bone == "upperleg_l" and clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			found_leg = true
		if bone == "root" and clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
			found_bob = true
	assert_true(found_leg, "no rotation track for upperleg_l")
	assert_true(found_bob, "no position track for the root bob")


func test_clips_loop_without_a_jump() -> void:
	var clip := HumanoidAnimation.build_clip(HumanoidGait.default_gaits()[3], TRACK_ROOT)
	for track in clip.get_track_count():
		var key_count := clip.track_get_key_count(track)
		assert_true(key_count >= 2, "track %d has too few keys" % track)
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			var first_rotation: Quaternion = clip.track_get_key_value(track, 0)
			var last_rotation: Quaternion = clip.track_get_key_value(track, key_count - 1)
			assert_true(first_rotation.angle_to(last_rotation) < 0.01, "track %d does not close its loop" % track)
		elif clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
			var first_position: Vector3 = clip.track_get_key_value(track, 0)
			var last_position: Vector3 = clip.track_get_key_value(track, key_count - 1)
			assert_vector_almost_eq(first_position, last_position, 0.0001, "bob does not close its loop")


func test_legs_are_opposite_and_arms_counter_swing() -> void:
	var gait := HumanoidGait.default_gaits()[2]
	var left_leg := HumanoidAnimation.sample_bone_rotation(gait, "upperleg_l", 0.25)
	var right_leg := HumanoidAnimation.sample_bone_rotation(gait, "upperleg_r", 0.25)
	assert_true(left_leg.x > 0.1, "left leg should be forward at a quarter cycle")
	assert_true(right_leg.x < -0.1, "right leg should be back at a quarter cycle")
	var left_arm := HumanoidAnimation.sample_bone_rotation(gait, "upperarm_l", 0.25)
	assert_true(left_arm.x * left_leg.x < 0.0, "the left arm must swing against the left leg")


func test_knees_flex_when_the_leg_travels_behind() -> void:
	var gait := HumanoidGait.default_gaits()[3]
	var forward := HumanoidAnimation.sample_bone_rotation(gait, "lowerleg_l", 0.25).x
	var behind := HumanoidAnimation.sample_bone_rotation(gait, "lowerleg_l", 0.75).x
	assert_true(behind < forward, "the knee must bend more behind the body")
	assert_true(behind < 0.0, "knee flexion is a negative rotation")


func test_bob_is_zero_at_the_cycle_boundaries() -> void:
	var gait := HumanoidGait.default_gaits()[2]
	assert_almost_eq(HumanoidAnimation.sample_bob(gait, 0.0), 0.0, 0.0001)
	assert_almost_eq(HumanoidAnimation.sample_bob(gait, 1.0), 0.0, 0.0001)
	assert_true(HumanoidAnimation.sample_bob(gait, 0.25) > 0.0)


func test_library_key_names_the_clip_inside_the_library() -> void:
	assert_eq(HumanoidAnimation.library_key(&"humanoid", &"run"), &"humanoid/run")
