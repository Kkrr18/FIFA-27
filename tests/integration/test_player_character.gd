extends TestCase
## The assembled player: rig, body, kit, head socket and animation.
##
## The player is added to the real scene tree first, then asked to build
## explicitly. Both steps matter: being in the tree is what lets bone attachments
## resolve their bone, and building explicitly makes the result deterministic
## instead of depending on exactly when the engine fires `_ready`. The game
## itself never calls these — `_ready` does, and `build()`/`setup()` are
## idempotent, so the same code runs either way.
##
## What these cannot check is anything that needs rendered frames. That stays a
## manual acceptance step.

const PLAYER_SCENE := "res://scenes/players/player.tscn"


func test_character_assembles() -> void:
	var player := _spawn()
	if player == null:
		return
	var appearance := _appearance_of(player)
	if appearance == null:
		_despawn(player)
		return
	assert_true(appearance.is_built(), "the appearance did not build")
	assert_true(appearance.skeleton != null, "no skeleton")
	if appearance.skeleton != null:
		assert_eq(appearance.skeleton.get_bone_count(), HumanoidRig.bone_names().size())
	assert_eq(appearance.part_count(), 16, "the body should have sixteen parts")
	_despawn(player)


func test_head_anchor_sits_on_the_head_bone() -> void:
	var player := _spawn()
	if player == null:
		return
	var appearance := _appearance_of(player)
	if appearance == null:
		_despawn(player)
		return
	assert_true(appearance.head_anchor != null, "no HeadAnchor")
	if appearance.head_anchor == null:
		_despawn(player)
		return
	assert_eq(String(appearance.head_anchor.bone_name), "head")
	assert_true(appearance.current_head() != null, "no head attached")
	assert_true(appearance.current_hair() != null, "no hair attached")
	var head := appearance.current_head()
	if head != null:
		assert_true(head.get_parent() == appearance.head_anchor, "the head is not parented to the anchor")
	_despawn(player)


func test_existing_gameplay_modules_still_hang_off_the_player() -> void:
	var player := _spawn()
	if player == null:
		return
	assert_true(player is PlayerMotor, "the root must still be a PlayerMotor")
	assert_true(player.get_node_or_null("Collision") is CollisionShape3D)
	assert_true(player.get_node_or_null("Controller") is PlayerController)
	assert_true(player.get_node_or_null("Interaction") is BallInteraction)
	_despawn(player)


func test_animation_library_is_registered() -> void:
	var player := _spawn()
	if player == null:
		return
	var animation_player := player.get_node_or_null("AnimationPlayer") as AnimationPlayer
	assert_true(animation_player != null, "no AnimationPlayer")
	if animation_player != null:
		assert_true(animation_player.has_animation_library(&"humanoid"), "no 'humanoid' animation library")
		for clip in ["idle", "walk", "run", "sprint"]:
			assert_true(animation_player.has_animation("humanoid/%s" % clip), "missing clip '%s'" % clip)
	_despawn(player)


func test_blend_space_has_one_point_per_gait() -> void:
	var player := _spawn()
	if player == null:
		return
	var animation_tree := player.get_node_or_null("AnimationTree") as AnimationTree
	assert_true(animation_tree != null, "no AnimationTree")
	if animation_tree != null:
		var blend_tree := animation_tree.tree_root as AnimationNodeBlendTree
		assert_true(blend_tree != null, "the tree root is not a blend tree")
		if blend_tree != null:
			var space := blend_tree.get_node(&"locomotion") as AnimationNodeBlendSpace1D
			assert_true(space != null, "no locomotion blend space")
			if space != null:
				assert_eq(space.get_blend_point_count(), 4)
				assert_almost_eq(space.get_blend_point_position(0), 0.0)
				assert_almost_eq(space.get_blend_point_position(1), 1.9)
				assert_almost_eq(space.get_blend_point_position(2), 5.4)
				assert_almost_eq(space.get_blend_point_position(3), 8.2)
	_despawn(player)


func test_the_run_clip_actually_moves_the_bones() -> void:
	# The single most important check in this file: a clip whose track path does
	# not resolve is a silent failure — the character just stands still while
	# running. Playing it forward and reading the bone pose makes that impossible.
	var player := _spawn()
	if player == null:
		return
	var appearance := _appearance_of(player)
	var animation_player := player.get_node_or_null("AnimationPlayer") as AnimationPlayer
	var animation_tree := player.get_node_or_null("AnimationTree") as AnimationTree
	if appearance == null or appearance.skeleton == null or animation_player == null or animation_tree == null:
		fail("the player is missing its character or animation nodes")
		_despawn(player)
		return
	if not animation_player.has_animation("humanoid/run"):
		fail("the run clip is not registered")
		_despawn(player)
		return

	animation_tree.active = false
	animation_player.play("humanoid/run")
	animation_player.advance(0.2)

	var leg := appearance.skeleton.find_bone("upperleg_l")
	assert_true(leg >= 0, "upperleg_l is missing from the rig")
	if leg >= 0:
		var pose := appearance.skeleton.get_bone_pose_rotation(leg)
		assert_true(
			pose.angle_to(Quaternion.IDENTITY) > 0.05,
			"the run clip did not rotate upperleg_l at t=0.2s"
		)
	_despawn(player)


func test_swapping_the_head_leaves_the_body_alone() -> void:
	var player := _spawn()
	if player == null:
		return
	var appearance := _appearance_of(player)
	if appearance == null or appearance.skeleton == null:
		_despawn(player)
		return

	var skeleton_id := appearance.skeleton.get_instance_id()
	var body_parts := appearance.part_count()
	var first_head := appearance.current_head()
	assert_true(first_head != null, "no head to replace")
	if first_head == null:
		_despawn(player)
		return
	var first_head_id := first_head.get_instance_id()

	var replacement := appearance.set_head_scene(load(PlayerAppearance.DEFAULT_HEAD_SCENE) as PackedScene)
	assert_true(replacement != null, "the replacement head was not created")
	assert_true(is_instance_valid(replacement), "the replacement head is not valid")
	assert_false(is_instance_valid(first_head), "the old head is still alive")
	if replacement != null:
		assert_true(replacement.get_instance_id() != first_head_id, "the head was not actually replaced")
		assert_true(replacement.get_parent() == appearance.head_anchor)

	assert_eq(appearance.skeleton.get_instance_id(), skeleton_id, "the skeleton was rebuilt")
	assert_eq(appearance.part_count(), body_parts, "the body was rebuilt")
	_despawn(player)


func test_swapping_the_hair_keeps_the_head() -> void:
	var player := _spawn()
	if player == null:
		return
	var appearance := _appearance_of(player)
	if appearance == null or appearance.skeleton == null:
		_despawn(player)
		return
	var head := appearance.current_head()
	if head == null:
		fail("no head to preserve")
		_despawn(player)
		return
	var head_id := head.get_instance_id()

	var hair := appearance.set_hair_scene(load(PlayerAppearance.DEFAULT_HAIR_SCENE) as PackedScene)
	assert_true(hair != null, "the replacement hair was not created")
	var head_after := appearance.current_head()
	assert_true(head_after != null, "the head disappeared")
	if head_after != null:
		assert_eq(head_after.get_instance_id(), head_id, "the head was replaced by a hair swap")
	_despawn(player)


func _appearance_of(player: Node) -> PlayerAppearance:
	var appearance := player.get_node_or_null("Character") as PlayerAppearance
	assert_true(appearance != null, "the player has no Character node")
	return appearance


func _spawn() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		fail("no SceneTree; this test needs the real scene tree")
		return null
	var scene := load(PLAYER_SCENE) as PackedScene
	if scene == null:
		fail("player.tscn did not load")
		return null
	var player := scene.instantiate()
	if player == null:
		fail("player.tscn did not instantiate")
		return null
	tree.root.add_child(player)

	# Build explicitly so the result does not depend on _ready timing.
	var appearance := player.get_node_or_null("Character") as PlayerAppearance
	if appearance != null:
		appearance.build()
	var controller := player.get_node_or_null("AnimationController") as AnimationController
	if controller != null:
		controller.setup()
	return player


func _despawn(player: Node) -> void:
	if player == null:
		return
	var parent := player.get_parent()
	if parent != null:
		parent.remove_child(player)
	player.free()
