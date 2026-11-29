class_name BallPhysics
extends RefCounted
## Pure ball physics: constants and force models with no scene-tree dependency.
##
## Everything here is a static function so it can be unit-tested headlessly and
## reused later by the AI (trajectory prediction), the replay system and the
## kickoff routines without dragging a RigidBody3D along.
##
## The ball itself is a RigidBody3D driven by these forces (see
## BallController). If the built-in solver ever proves too coarse for shots and
## curve, the replacement integrator will live here as well, and the gameplay
## code above will not change.

## Regulation size 5 ball.
const RADIUS := 0.11
const MASS := 0.43
## Diameter, handy for meshes and goal-line tests.
const DIAMETER := RADIUS * 2.0

## Default gravity, matching the project setting. Kept explicit so the
## trajectory helpers work in isolation.
const GRAVITY := 9.8

const DEFAULT_AIR_DENSITY := 1.225
const DEFAULT_DRAG_COEFFICIENT := 0.25
## Tuned so a hard shot with heavy spin bends a realistic amount.
const DEFAULT_MAGNUS_COEFFICIENT := 0.0012


## Cross-sectional area of the ball, in square metres.
static func cross_section() -> float:
	return PI * RADIUS * RADIUS


## Aerodynamic drag: opposes the velocity and grows with its square.
## F = -0.5 * rho * Cd * A * |v| * v
static func drag_force(
	velocity: Vector3,
	air_density := DEFAULT_AIR_DENSITY,
	drag_coefficient := DEFAULT_DRAG_COEFFICIENT
) -> Vector3:
	var speed := velocity.length()
	if speed < 0.001:
		return Vector3.ZERO
	return -0.5 * air_density * drag_coefficient * cross_section() * speed * velocity


## Magnus force: the sideways push created by spin.
## The direction is perpendicular to both the spin axis and the velocity, which
## is what makes a curled shot bend away from its initial line.
static func magnus_force(
	velocity: Vector3,
	angular_velocity: Vector3,
	coefficient := DEFAULT_MAGNUS_COEFFICIENT
) -> Vector3:
	if velocity.length_squared() < 0.0001 or angular_velocity.length_squared() < 0.0001:
		return Vector3.ZERO
	return angular_velocity.cross(velocity) * coefficient


## Build the initial velocity of a kick.
## `direction` only needs a horizontal component; `power` is in m/s and `loft`
## is the launch angle in radians (0 = flat along the grass).
static func kick_velocity(direction: Vector3, power: float, loft := 0.0) -> Vector3:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3.FORWARD
	flat = flat.normalized()
	var launch := (flat * cos(loft) + Vector3.UP * sin(loft)).normalized()
	return launch * maxf(power, 0.0)


## Rolling resistance on grass: a ball does not roll forever.
##
## Applied only while the ball is on the ground, so a shot in flight keeps its
## air drag instead. It is a force, so the solver still owns the movement: the
## ball is never stopped by setting its velocity from outside.
const DEFAULT_ROLLING_RESISTANCE := 0.35


## Horizontal velocity of a vector, with height dropped.
static func planar(velocity: Vector3) -> Vector3:
	return Vector3(velocity.x, 0.0, velocity.z)


## Force slowing a ball that is rolling on the ground.
static func rolling_force(
	velocity: Vector3,
	grounded: bool,
	coefficient := DEFAULT_ROLLING_RESISTANCE
) -> Vector3:
	if not grounded:
		return Vector3.ZERO
	var flat := planar(velocity)
	if flat.length_squared() < 0.0001:
		return Vector3.ZERO
	return -flat * coefficient * MASS


## Force slowing a ball that is rolling on the ground.
static func rolling_force(
	velocity: Vector3,
	grounded: bool,
	coefficient := DEFAULT_ROLLING_RESISTANCE
) -> Vector3:
	if not grounded:
		return Vector3.ZERO
	var flat := planar(velocity)
	if flat.length_squared() < 0.0001:
		return Vector3.ZERO
	return -flat * coefficient * MASS


## Seconds until a ball released at `start_height` with `vertical_speed` lands
## back on the ground, ignoring drag. Used by the AI to time headers and by the
## goalkeeper logic to time dives.
static func time_to_ground(start_height: float, vertical_speed: float, gravity := GRAVITY) -> float:
	if gravity <= 0.0:
		return 0.0
	var a := -0.5 * gravity
	var b := vertical_speed
	var c := start_height
	var discriminant := b * b - 4.0 * a * c
	if discriminant < 0.0:
		return 0.0
	var root := (-b - sqrt(discriminant)) / (2.0 * a)
	return maxf(root, 0.0)
