class_name DribbleModel
extends RefCounted
## Where the ball belongs while a player runs with it, and how one touch gets it
## there.
##
## The ball is never attached to the player. It stays a rigid body that receives
## a short push and then drifts on its own until the next touch, which is the
## whole difference between dribbling and a ball glued to the feet.
##
## The model is a spring on the ball's *velocity*, aimed at a target point in
## front of the feet that moves further out the faster the player runs. A touch
## corrects only part of the way, so the ball rolls ahead, the player catches it,
## and the next touch happens — never a teleport, never a magnet.
##
## Pure: no nodes and no physics server. BallInteraction applies the impulse.

## Distance the ball is carried ahead of the feet, at rest and at full sprint.
const LEAD_AT_REST := 0.45
const LEAD_AT_SPRINT := 1.20
## How far from the player's feet a foot can still reach the ball, in metres.
const TOUCH_RANGE := 1.05
## Drift from the target point that makes a touch due, in metres.
const DRIFT_TOLERANCE := 0.16
## Spring stiffness pulling the ball toward the target, in 1/s.
const STIFFNESS := 5.0
## Ceiling on the speed a touch can add toward the target, in m/s.
const MAX_CORRECTION := 2.6
## Ceiling on the ball speed a touch can create, in m/s.
const MAX_SPEED := 9.5
## How much faster than the player a single push may send the ball, in m/s.
##
## A foot cannot throw the ball forward faster than it is itself travelling,
## plus a push. Without this cap the spring takes the ball away from the player
## entirely and it never comes back.
const MAX_PUSH := 2.2
## Fraction of the velocity difference one touch removes.
const TOUCH_GAIN := 0.6
## Seconds between touches: slow players touch often, fast players rarely.
const INTERVAL_AT_REST := 0.20
const INTERVAL_AT_SPRINT := 0.10


## Distance ahead of the feet the ball is carried at this speed.
static func lead_distance(speed: float, sprint_speed: float) -> float:
	var ratio := clampf(speed / maxf(sprint_speed, 0.001), 0.0, 1.0)
	return lerpf(LEAD_AT_REST, LEAD_AT_SPRINT, ratio)


## The point in front of the player the next touch aims the ball at.
static func target_position(
	player_position: Vector3,
	facing: Vector3,
	speed: float,
	sprint_speed: float
) -> Vector3:
	var flat := BallPhysics.planar(facing)
	if flat.length_squared() < 0.0001:
		flat = Vector3.FORWARD
	return player_position + flat.normalized() * lead_distance(speed, sprint_speed)


## The velocity the ball should have to stay under control.
##
## The player's own velocity carries the ball along; the correction term closes
## the gap to the target point and is capped, so a ball that drifted away comes
## back at a believable pace rather than snapping into place.
static func carry_velocity(
	ball_position: Vector3,
	player_position: Vector3,
	player_velocity: Vector3,
	facing: Vector3,
	sprint_speed: float
) -> Vector3:
	var player_flat := BallPhysics.planar(player_velocity)
	var target := target_position(player_position, facing, player_flat.length(), sprint_speed)
	var error := BallPhysics.planar(target - ball_position)
	var correction := (error * STIFFNESS).limit_length(MAX_CORRECTION)
	var desired := player_flat + correction

	# The push is bounded relative to the player's own speed. A ball sent
	# faster than this outruns the player, leaves the reach and is lost.
	var forward := BallPhysics.planar(facing)
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	var push_cap := player_flat.length() + MAX_PUSH
	var along := desired.dot(forward)
	if along > push_cap:
		desired -= forward * (along - push_cap)

	return desired.limit_length(MAX_SPEED)


## The impulse for one touch: part of the way from the ball's current velocity
## to the velocity it should have.
static func touch_impulse(
	ball_velocity: Vector3,
	desired_velocity: Vector3,
	gain := TOUCH_GAIN
) -> Vector3:
	return (desired_velocity - ball_velocity) * clampf(gain, 0.0, 1.0) * BallPhysics.MASS


## Seconds until the next touch is allowed at this speed.
static func touch_interval(speed: float, sprint_speed: float) -> float:
	var ratio := clampf(speed / maxf(sprint_speed, 0.001), 0.0, 1.0)
	return lerpf(INTERVAL_AT_REST, INTERVAL_AT_SPRINT, ratio)


## Whether a touch is due: the ball is within reach and has drifted from the
## target point by more than the tolerance.
static func needs_touch(
	distance_from_player: float,
	drift: float,
	reach := TOUCH_RANGE,
	tolerance := DRIFT_TOLERANCE
) -> bool:
	return distance_from_player <= reach and drift > tolerance


## How far the ball is from where it should be.
static func drift(ball_position: Vector3, target: Vector3) -> float:
	return BallPhysics.planar(ball_position - target).length()
