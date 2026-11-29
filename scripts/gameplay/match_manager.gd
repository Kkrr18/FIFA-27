class_name MatchManager
extends Node3D
## Coordinator of a match.
##
## It owns the match state machine, the clock, the score and the squad, and it
## is the only node allowed to change them. It deliberately does *not* implement
## rules, AI or physics itself: those live in their own modules (MatchRules,
## FootballAI, BallPhysics) and will plug in here as they are built.
##
## State flow for V0.1:
##
##   KICKOFF -> PLAYING -> GOAL -> KICKOFF (after the celebration)
##                     \-> FULL_TIME (after the second half)
##
## PAUSED can be entered from any of them and returns to the previous one.

enum State { KICKOFF, PLAYING, GOAL, PAUSED, FULL_TIME }

## Seconds the players stand in position before the whistle.
const KICKOFF_DELAY := 2.0
## Seconds between a goal and the next kickoff.
const GOAL_PAUSE := 3.5
## How many periods make a match.
const PERIODS := 2

## Squad layout for V0.1: one controlled home player.
## `offset` is (fraction of half-length, fraction of half-width). The formation
## and tactics modules replace this table in stages 5 and 6.
const V01_SQUAD := [
	{"team": 0, "offset": Vector2(-0.12, 0.0)},
]

@export var players_root_path: NodePath = ^"Players"
@export var player_scene: PackedScene

var state: State = State.KICKOFF
var home_score := 0
var away_score := 0
var clock := MatchClock.new()
var ball: BallController
var camera: BroadcastCamera

var _players: Array[PlayerMotor] = []
var _state_time := 0.0
var _state_before_pause: State = State.KICKOFF
var _previous_ball_position := Vector3.ZERO
var _has_previous_ball := false


func _ready() -> void:
	add_to_group("match_manager")
	clock.period_length = GameConfig.half_length_minutes * MatchClock.SECONDS_PER_MINUTE
	clock.time_scale = GameConfig.time_scale
	ball = _find_ball()
	camera = _find_camera()
	_spawn_players()
	_wire_players()
	_set_state(State.KICKOFF)
	EventBus.match_started.emit()


func _physics_process(delta: float) -> void:
	match state:
		State.KICKOFF:
			_state_time += delta
			if _state_time >= KICKOFF_DELAY:
				_set_state(State.PLAYING)
		State.PLAYING:
			_tick_playing(delta)
		State.GOAL:
			_state_time += delta
			if _state_time >= GOAL_PAUSE:
				_set_state(State.KICKOFF)
		_:
			pass


func _process(_delta: float) -> void:
	if InputManager.just_pressed(&"pause_match"):
		_toggle_pause()


## Human-readable state, for the debug overlay and later the HUD.
func state_name() -> String:
	return String(State.keys()[state])


## Who the camera should follow.
func focus_node() -> Node3D:
	if ball != null:
		return ball
	if not _players.is_empty():
		return _players[0]
	return null


func _tick_playing(delta: float) -> void:
	clock.advance(delta)
	_track_ball()
	if clock.is_period_over():
		_end_period()


func _track_ball() -> void:
	if ball == null:
		return
	var current := ball.global_position
	if _has_previous_ball:
		var crossed := GoalLine.crossing(_previous_ball_position, current)
		if crossed != GoalLine.NO_GOAL:
			_register_goal(crossed)
	_previous_ball_position = current
	_has_previous_ball = true


func _register_goal(goal_side: int) -> void:
	if goal_side == GoalLine.AWAY_GOAL:
		home_score += 1
	else:
		away_score += 1
	EventBus.goal_scored.emit(goal_side, home_score, away_score)
	_set_state(State.GOAL)


func _end_period() -> void:
	EventBus.period_ended.emit(clock.period)
	if clock.period >= PERIODS:
		_set_state(State.FULL_TIME)
	else:
		clock.next_period()
		_set_state(State.KICKOFF)


func _set_state(new_state: State) -> void:
	state = new_state
	_state_time = 0.0
	match state:
		State.KICKOFF:
			clock.running = false
			_reset_positions()
		State.PLAYING:
			clock.running = true
			# The ball was teleported for the kickoff, so the first step would
			# otherwise look like a goal.
			_has_previous_ball = false
		State.GOAL:
			clock.running = false
		State.PAUSED:
			clock.running = false
		State.FULL_TIME:
			clock.running = false
			EventBus.match_ended.emit(home_score, away_score)
	EventBus.match_state_changed.emit(state)


func _toggle_pause() -> void:
	if state == State.PAUSED:
		_set_state(_state_before_pause)
	elif state != State.FULL_TIME:
		_state_before_pause = state
		_set_state(State.PAUSED)


func _reset_positions() -> void:
	for player in _players:
		player.reset_to(player.home_position)
	if ball != null:
		ball.reset_at(Vector3.ZERO)


func _spawn_players() -> void:
	var root := get_node_or_null(players_root_path)
	if root == null:
		root = self
	if player_scene == null:
		push_error("MatchManager: player_scene is not set; no squad will be spawned")
		return
	for entry in V01_SQUAD:
		var player := player_scene.instantiate() as PlayerMotor
		if player == null:
			push_error("MatchManager: player scene root is not a PlayerMotor")
			continue
		var offset: Vector2 = entry["offset"]
		player.team = int(entry["team"])
		player.home_position = PitchSpec.kickoff_offset(offset, 1.0 if player.team == 0 else -1.0)
		player.position = player.home_position
		root.add_child(player)
		_players.append(player)


func _wire_players() -> void:
	for player in _players:
		player.setup_references(ball)
	if camera != null:
		camera.focus = focus_node()


func _find_ball() -> BallController:
	var node := get_tree().get_first_node_in_group("ball")
	if node is BallController:
		return node
	return find_child("Ball", true, false) as BallController


func _find_camera() -> BroadcastCamera:
	var node := get_tree().get_first_node_in_group("match_camera")
	if node is BroadcastCamera:
		return node
	return find_child("Camera", true, false) as BroadcastCamera
