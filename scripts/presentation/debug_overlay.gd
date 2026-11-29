class_name DebugOverlay
extends CanvasLayer
## In-game developer overlay (F3).
##
## Required by the project's quality rules: no system counts as working unless
## its internal state can be observed while the game runs. It reads only from
## groups, so it never breaks when the scene tree is reorganised.

@export var enabled_on_start := true

var _label: Label


func _ready() -> void:
	layer = 100
	_label = Label.new()
	_label.position = Vector2(20.0, 16.0)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_label)
	visible = enabled_on_start


func _process(_delta: float) -> void:
	if InputManager.just_pressed(&"toggle_debug"):
		visible = not visible
		GameConfig.show_debug_overlay = visible
		EventBus.debug_toggled.emit(visible)

	if not visible:
		return
	_label.text = _build_report()


func _build_report() -> String:
	var lines: Array[String] = []
	var project_version: Variant = ProjectSettings.get_setting("application/config/version", "0.0.0")
	lines.append("FIFA 27  ·  v%s" % str(project_version))

	var manager := get_tree().get_first_node_in_group("match_manager") as MatchManager
	if manager != null:
		lines.append("state  %s   clock %s   half %d" % [
			manager.state_name(), manager.clock.display(), manager.clock.period
		])
		lines.append("score  %d - %d" % [manager.home_score, manager.away_score])

	var ball := get_tree().get_first_node_in_group("ball") as BallController
	if ball != null:
		var ball_position := ball.global_position
		lines.append("ball   %.1f m/s   y %.2f   x %.1f  z %.1f" % [
			ball.speed(), ball_position.y, ball_position.x, ball_position.z
		])

	var player := get_tree().get_first_node_in_group("players") as PlayerMotor
	if player != null:
		var player_position := player.global_position
		lines.append("player %.1f m/s   x %.1f  z %.1f" % [
			player.get_planar_speed(), player_position.x, player_position.z
		])

	var animator := get_tree().get_first_node_in_group("animation_controller") as AnimationController
	if animator != null:
		lines.append("anim   blend %.2f   lean %+.1f deg   action %s" % [
			animator.blend_value(), animator.lean_degrees(), String(animator.last_action())
		])

	if player != null:
		var interaction := player.ball_interaction()
		if interaction != null:
			lines.append("touch  %.2f m   %d carries" % [
				interaction.distance_to_ball(), interaction.touch_count()
			])

	lines.append("fps    %d" % Engine.get_frames_per_second())
	return "\n".join(lines)
