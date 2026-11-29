extends TestCase
## Scene smoke tests: every shipped scene loads, instantiates and has the parts
## the systems expect. This catches a broken .tscn or a renamed node before a
## human ever presses Play.

const SCENE_PATHS := [
	"res://scenes/boot/boot.tscn",
	"res://scenes/ball/ball.tscn",
	"res://scenes/players/player.tscn",
	"res://scenes/players/parts/head_default.tscn",
	"res://scenes/players/parts/hair_short.tscn",
	"res://scenes/match/match.tscn",
]


func test_all_scenes_load_and_instantiate() -> void:
	for path in SCENE_PATHS:
		var scene := load(path) as PackedScene
		assert_true(scene != null, "%s failed to load" % path)
		if scene == null:
			continue
		var node := scene.instantiate()
		assert_true(node != null, "%s failed to instantiate" % path)
		if node != null:
			node.free()


func test_player_scene_has_the_expected_parts() -> void:
	var scene := load("res://scenes/players/player.tscn") as PackedScene
	assert_true(scene != null)
	if scene == null:
		return
	var player := scene.instantiate()
	assert_true(player is PlayerMotor, "player root must be a PlayerMotor")
	assert_true(player.get_node_or_null("Collision") != null, "player needs a collision shape")
	assert_true(player.get_node_or_null("Controller") != null, "player needs a human controller")
	assert_true(player.get_node_or_null("Interaction") != null, "player needs ball interaction")
	assert_true(player.get_node_or_null("Interaction") is BallInteraction)
	player.free()


func test_ball_scene_matches_the_physics_spec() -> void:
	var scene := load("res://scenes/ball/ball.tscn") as PackedScene
	assert_true(scene != null)
	if scene == null:
		return
	var ball := scene.instantiate()
	assert_true(ball is BallController, "ball root must be a BallController")
	assert_almost_eq((ball as RigidBody3D).mass, BallPhysics.MASS, 0.001)
	assert_true((ball as RigidBody3D).continuous_cd, "a struck ball needs continuous collision detection")
	ball.free()


func test_match_scene_has_every_system_mounted() -> void:
	var scene := load("res://scenes/match/match.tscn") as PackedScene
	assert_true(scene != null)
	if scene == null:
		return
	var match_node := scene.instantiate()
	assert_true(match_node is MatchManager, "match root must be the MatchManager")
	assert_true(match_node.get_node_or_null("Ball") != null, "the match needs a ball")
	assert_true(match_node.get_node_or_null("Pitch") != null, "the match needs a pitch")
	assert_true(match_node.get_node_or_null("Camera") != null, "the match needs a camera")
	assert_true(match_node.get_node_or_null("Players") != null, "the match needs a players root")
	assert_true(match_node.get_node_or_null("Sun") != null, "the match needs a light")
	match_node.free()
