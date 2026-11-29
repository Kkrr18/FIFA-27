extends TestCase
## Player and ball together: the actions reach the ball, and the actions reach
## the animation.
##
## What a headless run cannot do is step the physics server, so this file checks
## the wiring and the immediate effects — a strike sets the ball's velocity at
## once, a signal fires, the body plays the action. The forces a touch applies
## between steps are covered by the pure models (DribbleModel,
## ReceptionModel), where the numbers are exact.

const PLAYER_SCENE := "res://scenes/players/player.tscn"
const BALL_SCENE := "res://scenes/ball/ball.tscn"


func test_the_tree_plays_actions_over_locomotion() -> void:
	var rig := _spawn()
	if rig.is_empty():
		return
	var tree := rig["tree"] as AnimationTree
	var blend_tree := tree.tree_root as AnimationNodeBlendTree
	assert_true(blend_tree != null, "the tree root is not a blend tree")
	if blend_tree != null:
		assert_true(blend_tree.has_node(&"locomotion"), "no locomotion node")
		for action in AnimationController.ACTION_NODES:
			assert_true(blend_tree.has_node(action), "no '%s' action node" % action)
		var space := blend_tree.get_node(&"locomotion") as AnimationNodeBlendSpace1D
		assert_true(space != null, "locomotion is not a blend space")
		if space != null:
			assert_eq(space.get_blend_point_count(), 4)
	_cleanup(rig)


func test_asking_for_an_action_that_does_not_exist_returns_false() -> void:
	var rig := _spawn()
	if rig.is_empty():
		return
	var animator := rig["animator"] as AnimationController
	assert_true(animator != null, "no animation controller")
	if animator != null:
		assert_false(animator.play_action(&"somersault"), "an unknown action must be refused")
		assert_true(animator.play_action(&"shoot"), "a known action must be accepted")
		assert_eq(animator.last_action(), &"shoot")
	_cleanup(rig)


func test_a_pass_leaves_the_ball_and_plays_the_pass_animation() -> void:
	var rig := _spawn()
	if rig.is_empty():
		return
	var interaction := rig["interaction"] as BallInteraction
	var ball := rig["ball"] as BallController
	var animator := rig["animator"] as AnimationController
	if interaction == null or ball == null or animator == null:
		fail("the player is missing its interaction, ball or animator")
		_cleanup(rig)
		return

	_place_ball_in_front(rig["player"] as PlayerMotor, ball, 0.5)
	ball.linear_velocity = Vector3.ZERO

	var passed := [false]
	interaction.passed.connect(func(_power: float) -> void: passed[0] = true)

	assert_true(interaction.try_pass(0.5), "the pass should reach a ball half a metre away")
	assert_true(passed[0], "the pass signal did not fire")
	assert_eq(animator.last_action(), &"pass", "the body did not play the pass")
	assert_true(ball.linear_velocity.length() > 6.0, "the ball did not leave")
	assert_true(ball.linear_velocity.z < 0.0, "the pass went the wrong way")
	_cleanup(rig)


func test_a_charged_shot_is_harder_than_a_pass() -> void:
	var rig := _spawn()
	if rig.is_empty():
		return
	var interaction: BallInteraction = rig["interaction"] as BallInteraction
	var ball: BallController = rig["ball"] as BallController
	if interaction == null or ball == null:
		fail("the player has no interaction or ball")
		_cleanup(rig)
		return

	_place_ball_in_front(rig["player"] as PlayerMotor, ball, 0.5)
	assert_true(interaction.try_pass(1.0), "the long pass should reach")
	var pass_speed := ball.linear_velocity.length()

	_place_ball_in_front(rig["player"] as PlayerMotor, ball, 0.5)
	assert_true(interaction.try_kick(1.0), "the shot should reach")
	var shot_speed := ball.linear_velocity.length()

	assert_true(shot_speed > pass_speed, "a charged shot must be harder than a long pass")

	# A tap is weaker than a charged shot, from the same spot.
	_place_ball_in_front(rig["player"] as PlayerMotor, ball, 0.5)
	assert_true(interaction.try_kick(0.0), "the tap should reach")
	assert_true(ball.linear_velocity.length() < shot_speed, "a tap must be weaker than a full shot")
	_cleanup(rig)


func test_a_player_with_no_ball_in_reach_cannot_pass_or_shoot() -> void:
	# Reach is the guard, and it needs no physics to check: a component with no
	# ball wired answers INF, which is out of any reach.
	var interaction := BallInteraction.new()
	interaction.reach = 0.01
	assert_false(interaction.can_touch(), "no ball means nothing in reach")
	assert_false(interaction.try_pass(0.5), "a pass must not reach it")
	assert_false(interaction.try_kick(0.5), "a shot must not reach it")
	interaction.free()


func test_the_body_plays_the_animation_of_the_action_that_happened() -> void:
	# The link between an action and the body is a signal. Pass and shot are
	# checked end to end above; this pins reception, whose geometry needs a
	# physics step to be real.
	var rig := _spawn()
	if rig.is_empty():
		return
	var interaction: BallInteraction = rig["interaction"] as BallInteraction
	var animator: AnimationController = rig["animator"] as AnimationController
	if interaction == null or animator == null:
		_cleanup(rig)
		return

	interaction.received.emit(14.0)
	assert_eq(animator.last_action(), &"receive", "the body did not play the reception")
	interaction.passed.emit(18.0)
	assert_eq(animator.last_action(), &"pass", "the body did not play the pass")
	interaction.shot.emit(26.0)
	assert_eq(animator.last_action(), &"shoot", "the body did not play the shot")
	_cleanup(rig)


## The names below are the interface between the code and the tree: getting one
## wrong does not raise an error, it just means the character never plays an
## action. This test is the only place that would notice.
func test_the_tree_exposes_the_parameters_the_character_writes() -> void:
	var rig := _spawn()
	if rig.is_empty():
		return
	var tree: AnimationTree = rig["tree"] as AnimationTree
	var names := _tree_parameters(tree)
	assert_true(
		names.has(String(AnimationController.BLEND_PARAMETER)),
		"no blend parameter '%s', got %s" % [String(AnimationController.BLEND_PARAMETER), str(names)]
	)
	for action in AnimationController.ACTION_NODES:
		var parameter := "parameters/%s/request" % String(action)
		assert_true(names.has(parameter), "no '%s' parameter" % parameter)
	_cleanup(rig)


func _tree_parameters(tree: AnimationTree) -> Array[String]:
	var names: Array[String] = []
	if tree == null:
		return names
	for entry in tree.get_property_list():
		var info: Dictionary = entry
		names.append(String(info.get("name", "")))
	return names


## Put the ball on the grass in front of the player, at rest.
##
## Through `reset_at`, the one API allowed to place the ball: writing the
## transform of a rigid body from outside is the physics server's business.
func _place_ball_in_front(player: PlayerMotor, ball: BallController, distance: float) -> void:
	if player == null or ball == null:
		return
	ball.reset_at(player.global_position + player.forward() * distance)


## Instantiate the player and a ball, wire them together, and hand back the
## nodes the tests read. Built explicitly so nothing depends on `_ready` timing.
func _spawn() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		fail("no SceneTree; this test needs the real scene tree")
		return {}

	var player_scene := load(PLAYER_SCENE) as PackedScene
	var ball_scene := load(BALL_SCENE) as PackedScene
	if player_scene == null or ball_scene == null:
		fail("the player or ball scene did not load")
		return {}

	var player := player_scene.instantiate() as PlayerMotor
	var ball := ball_scene.instantiate() as BallController
	if player == null or ball == null:
		fail("the player or ball scene did not instantiate")
		return {}

	tree.root.add_child(player)
	tree.root.add_child(ball)

	var appearance := player.get_node_or_null("Character") as PlayerAppearance
	if appearance != null:
		appearance.build()
	var animator := player.get_node_or_null("AnimationController") as AnimationController
	if animator != null:
		animator.setup()

	player.setup_references(ball)
	player.global_position = Vector3(0.0, 0.0, 0.0)
	ball.global_position = Vector3(0.0, BallPhysics.RADIUS, -0.5)

	var interaction := player.get_node_or_null("Interaction") as BallInteraction
	if interaction == null:
		fail("the player has no Interaction node")

	return {
		"player": player,
		"ball": ball,
		"interaction": interaction,
		"animator": animator,
		"tree": player.get_node_or_null("AnimationTree"),
	}


func _cleanup(rig: Dictionary) -> void:
	# Stop the animation before the character leaves the tree: an active tree
	# reads bone transforms while it tears down, which floods the log with
	# "!is_inside_tree" noise that would hide a real error.
	var player := rig.get("player") as Node
	if player != null:
		var tree := player.get_node_or_null("AnimationTree") as AnimationTree
		if tree != null:
			tree.active = false
	for key in ["player", "ball"]:
		var node := rig.get(key) as Node
		if node == null:
			continue
		var parent := node.get_parent()
		if parent != null:
			parent.remove_child(node)
		node.free()
