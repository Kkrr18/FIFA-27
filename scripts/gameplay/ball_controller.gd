class_name BallController
extends RigidBody3D
## The match ball.
##
## The body is a plain RigidBody3D so the built-in solver handles collisions with
## posts, players and the ground. Everything that makes a football *feel* like a
## football — drag and the Magnus effect — is applied as forces each physics
## step, and the maths lives in BallPhysics so it can be tested headlessly.
##
## A RigidBody3D is a starting point, not a dogma: BallPhysics is the seam where
## a custom integrator would be dropped in if the solver ever proves too coarse
## for struck balls. Gameplay code only ever calls `kick()` and `reset_at()`.

## Component name used by AudioStreamPlayer3D nodes later on.
@export var air_density := BallPhysics.DEFAULT_AIR_DENSITY
@export var drag_coefficient := BallPhysics.DEFAULT_DRAG_COEFFICIENT
@export var magnus_coefficient := BallPhysics.DEFAULT_MAGNUS_COEFFICIENT

## A reset requested while the physics server is mid-step is applied at the
## start of the next integration, which is the only safe moment to teleport.
var _reset_pending := false
var _reset_position := Vector3.ZERO

## Height above the ground, in ball radii, still counted as rolling on it.
const GROUND_TOLERANCE := 1.5


func _ready() -> void:
	add_to_group("ball")
	mass = BallPhysics.MASS
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _reset_pending:
		state.transform.origin = _reset_position
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		_reset_pending = false
		return

	var velocity := state.linear_velocity
	var spin := state.angular_velocity
	var grounded := state.transform.origin.y <= BallPhysics.RADIUS * GROUND_TOLERANCE
	state.apply_central_force(BallPhysics.drag_force(velocity, air_density, drag_coefficient))
	state.apply_central_force(BallPhysics.magnus_force(velocity, spin, magnus_coefficient))
	state.apply_central_force(BallPhysics.rolling_force(velocity, grounded))


## Strike the ball.
##
## `direction` is the horizontal aim; `power` is the launch speed in m/s; `loft`
## is the launch angle in radians; `spin` is the angular velocity applied to the
## ball, which is what makes the shot curve.
func kick(direction: Vector3, power: float, loft := 0.15, spin := Vector3.ZERO) -> void:
	sleeping = false
	linear_velocity = BallPhysics.kick_velocity(direction, power, loft)
	angular_velocity = spin
	EventBus.ball_kicked.emit(linear_velocity, spin)


## Put the ball back on the centre spot (or anywhere) at rest.
func reset_at(world_position: Vector3) -> void:
	_reset_position = world_position + Vector3.UP * BallPhysics.RADIUS
	_reset_pending = true
	# Also apply immediately so callers outside a physics step (tests, kickoff
	# while paused) see a consistent state.
	sleeping = false
	global_position = _reset_position
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func speed() -> float:
	return linear_velocity.length()


func is_airborne() -> bool:
	return global_position.y > BallPhysics.RADIUS * GROUND_TOLERANCE


## Change the ball's velocity through an impulse.
##
## This is the only way a touch is allowed to change the ball's motion: the
## position is never written, so nothing teleports, and the solver still decides
## what happens next. `fraction` in 0..1 lets a touch correct only part of the
## way, which is what keeps dribbling from looking magnetic.
func impulse_to(target_velocity: Vector3, fraction := 1.0) -> void:
	var change := target_velocity - linear_velocity
	if change.length_squared() < 0.000001:
		return
	sleeping = false
	apply_central_impulse(change * BallPhysics.MASS * clampf(fraction, 0.0, 1.0))
