extends TestCase
## The humanoid skeleton: hierarchy, rest geometry, and standing upright.

func test_every_bone_from_the_table_is_built() -> void:
	var skeleton := Skeleton3D.new()
	HumanoidRig.build(skeleton)
	assert_eq(skeleton.get_bone_count(), HumanoidRig.bone_names().size())
	for bone_name in HumanoidRig.bone_names():
		assert_true(skeleton.find_bone(bone_name) >= 0, "missing bone '%s'" % bone_name)
	skeleton.free()


func test_parents_are_wired() -> void:
	var skeleton := Skeleton3D.new()
	HumanoidRig.build(skeleton)

	var root_bone := skeleton.find_bone("root")
	var head := skeleton.find_bone("head")
	var neck := skeleton.find_bone("neck")
	var chest := skeleton.find_bone("chest")

	assert_eq(skeleton.get_bone_parent(root_bone), -1, "root has no parent")
	assert_eq(skeleton.get_bone_parent(neck), chest)
	assert_eq(skeleton.get_bone_parent(head), neck)
	assert_eq(skeleton.get_bone_parent(skeleton.find_bone("lowerleg_l")), skeleton.find_bone("upperleg_l"))
	assert_eq(skeleton.get_bone_parent(skeleton.find_bone("upperleg_r")), skeleton.find_bone("hips"))
	skeleton.free()


func test_rest_poses_match_the_bone_table() -> void:
	var skeleton := Skeleton3D.new()
	HumanoidRig.build(skeleton)
	for bone_name in HumanoidRig.bone_names():
		var index := skeleton.find_bone(bone_name)
		var expected := HumanoidRig.bone_position(bone_name)
		assert_vector_almost_eq(skeleton.get_bone_global_rest(index).origin, expected, 0.001, bone_name)
	skeleton.free()


func test_the_character_stands_in_its_rest_pose() -> void:
	# The rig must be in its rest pose, whichever way the engine composes rest
	# and pose — otherwise every bone collapses to the origin.
	#
	# Asserted on the local pose, not the global one: a Skeleton3D only computes
	# its global pose cache once it is inside the scene tree, so a global read
	# here would return the origin for every bone and prove nothing.
	var skeleton := Skeleton3D.new()
	HumanoidRig.build(skeleton)
	for bone_name in HumanoidRig.bone_names():
		var index := skeleton.find_bone(bone_name)
		var rest := skeleton.get_bone_rest(index)
		assert_vector_almost_eq(skeleton.get_bone_pose_position(index), rest.origin, 0.001, "%s position" % bone_name)
		assert_true(
			skeleton.get_bone_pose_rotation(index).angle_to(rest.basis.get_rotation_quaternion()) < 0.01,
			"%s rotation" % bone_name
		)
	skeleton.free()


func test_head_sits_at_head_height() -> void:
	var skeleton := Skeleton3D.new()
	HumanoidRig.build(skeleton)
	var head := skeleton.get_bone_global_rest(skeleton.find_bone("head")).origin
	assert_almost_eq(head.y, 1.56, 0.001)
	assert_almost_eq(head.x, 0.0, 0.001)
	skeleton.free()


func test_feet_reach_the_ground() -> void:
	var skeleton := Skeleton3D.new()
	HumanoidRig.build(skeleton)
	for foot_name in ["foot_l", "foot_r"]:
		var foot := skeleton.get_bone_global_rest(skeleton.find_bone(foot_name)).origin
		assert_true(foot.y > 0.0 and foot.y < 0.2, "%s at %.3f m" % [foot_name, foot.y])
	skeleton.free()


func test_rest_pose_repair_is_idempotent() -> void:
	var skeleton := Skeleton3D.new()
	HumanoidRig.build(skeleton)
	var head := skeleton.find_bone("head")
	var before := skeleton.get_bone_pose_position(head)
	HumanoidRig.ensure_rest_pose(skeleton)
	assert_vector_almost_eq(skeleton.get_bone_pose_position(head), before, 0.0001)
	skeleton.free()


func test_rebuilding_replaces_the_previous_rig() -> void:
	var skeleton := Skeleton3D.new()
	HumanoidRig.build(skeleton)
	HumanoidRig.build(skeleton)
	assert_eq(skeleton.get_bone_count(), HumanoidRig.bone_names().size())
	skeleton.free()
