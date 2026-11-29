class_name PlayerMotor
extends CharacterBody3D
## An outfield player as a physical entity.
##
## This node owns *how* a player moves, never *why*. Anything that wants a
## player to run — the human controller today, the football AI from stage 6 —
## calls `command_move()` once per physics step. Because the decision layer is a
## separate node, replacing a human with an AI is a matter of swapping children,
## not rewriting movement.
##
## The numbers for pace, acceleration and turning live in the MotionModel, so the
## feel of running is tuned in one place and measured in unit tests.

## 0 = home, 1 = away.
@export var team := 0
## Speed at full throttle without sprinting, in m/s.
@export var jog_speed := 5.4
## Speed at full throttle while sprinting, in m/s.
@export var sprint_speed := 8.2
@export var acceleration := 14.0
@export var deceleration := 22.0
## How fast the body turns to face the direction of travel, in rad/s.
@export var turn_speed := 10.0
## Fraction of speed lost when turning completely around.
@export var turn_penalty := 0.5

## Tactical anchor, set at kickoff. Used to reset positions and, later, as the
## base position the AI roams around.
var home_position := Vector3.ZERO

var _model := MotionModel.new()
var _wish_direction := Vector3.ZERO
var _wants_sprint := false
var _gravity := 20.0
var _interaction: BallInteraction
var _controller: PlayerController


func _ready() -> void:
	add_to_group("players")
	# Players feel snappier than a default-gravity capsule: twice gravity keeps
	# them glued to the grass without needing a custom ground check.
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * 2.0
	_model.acceleration = acceleration
	_model.deceleration = deceleration
	_model.turn_penalty = turn_penalty
	_model.max_speed = maxf(sprint_speed, jog_speed)
	_interaction = get_node_or_null("Interaction") as BallInteraction
	_controller = get_node_or_null("Controller") as PlayerController


func _physics_process(delta: float) -> void:
	var wish_speed := sprint_speed if _wants_sprint else jog_speed
	velocity = _model.step(velocity, _wish_direction, wish_speed, delta)
	if is_on_floor():
		# A small downward bias keeps the capsule snapped to the surface.
		velocity.y = -0.1
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	_face_direction_of_travel(delta)


## Movement intent for this step. `direction` is horizontal; its length acts as
## a throttle in 0..1.
func command_move(direction: Vector3, wants_sprint: bool) -> void:
	_wish_direction = Vector3(direction.x, 0.0, direction.z).limit_length(1.0)
	_wants_sprint = wants_sprint


## Give the player its ball and connect the child components. Called by the
## MatchManager once the squad is on the pitch.
func setup_references(ball: BallController) -> void:
	if _interaction == null:
		_interaction = get_node_or_null("Interaction") as BallInteraction
	if _controller == null:
		_controller = get_node_or_null("Controller") as PlayerController
	if _interaction != null:
		_interaction.setup(self, ball)
	if _controller != null:
		_controller.setup(self, _interaction)


## Teleport to a kickoff position, at rest.
func reset_to(world_position: Vector3) -> void:
	global_position = world_position + Vector3.UP * 0.05
	velocity = Vector3.ZERO
	_wish_direction = Vector3.ZERO
	_wants_sprint = false
	reset_physics_interpolation()


func get_planar_speed() -> float:
	return Vector3(velocity.x, 0.0, velocity.z).length()


## Unit vector the body is currently facing, flattened to the ground.
func forward() -> Vector3:
	var direction := -global_transform.basis.z
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return Vector3.FORWARD
	return direction.normalized()


## The ball, if this player has one wired up.
func ball_interaction() -> BallInteraction:
	return _interaction


func _face_direction_of_travel(delta: float) -> void:
	var planar := Vector3(velocity.x, 0.0, velocity.z)
	if planar.length_squared() < 0.04:
		return
	# A Node3D faces -Z, so the yaw that points -Z along `planar` is
	# atan2(-x, -z).
	var target := atan2(-planar.x, -planar.z)
	rotation.y = rotate_toward(rotation.y, target, turn_speed * delta)
