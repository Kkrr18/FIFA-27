class_name ReceptionModel
extends RefCounted
## The first touch: what the ball is doing after it reaches a player.
##
## A pass arriving at 18 m/s bounces off a standing player unless the touch
## absorbs it. This model decides how much of the incoming speed survives, in
## which direction the ball leaves, and therefore whether the player has the ball
## at their feet or has just deflected it.
##
## A hard ball and a high ball are both harder to control, and a player with poor
## control keeps less of it. Nothing here knows about buttons or attributes: the
## caller passes a quality in 0..1.
##
## Pure: no nodes and no physics server.

## Ball speed at which a first touch keeps the least it can, in m/s.
const HARD_BALL_SPEED := 60.0
## Best case: fraction of the incoming speed a perfect touch removes.
const MAX_ABSORB := 0.9
## The hardest ball still gives up at least this fraction of its speed.
const MIN_ABSORB_FRACTION := 0.3
## Fraction of the vertical speed kept, so a bouncing ball settles.
const VERTICAL_KEEP := 0.25
## Height above which the ball is controlled with the chest, not the feet.
const CHEST_HEIGHT := 0.9
## Fraction of the absorb lost when the ball arrives high.
const HIGH_BALL_PENALTY := 0.35
## How much of the player's own speed the ball leaves with, once controlled.
const CARRY_FRACTION := 0.75
## Below this ball speed there is nothing to absorb: the dribble takes over.
const RECEIVE_MIN_SPEED := 2.5


## Fraction of the incoming speed the touch removes: 0 is a deflection, MAX_ABSORB
## is a perfect trap.
static func absorb_factor(ball_speed: float, quality: float, height: float = 0.0) -> float:
	var speed_factor := clampf(1.0 - ball_speed / HARD_BALL_SPEED, MIN_ABSORB_FRACTION, 1.0)
	var height_factor := 1.0
	if height > CHEST_HEIGHT:
		height_factor = 1.0 - HIGH_BALL_PENALTY
	return clampf(clampf(quality, 0.0, 1.0) * MAX_ABSORB * speed_factor * height_factor, 0.0, MAX_ABSORB)


## The ball's velocity after the touch.
##
## Direction is kept for a ball the player is not running with; a moving player
## pulls it onto their own line, which is what makes a pass stick instead of
## bouncing off.
static func controlled_velocity(
	incoming: Vector3,
	player_velocity: Vector3,
	quality: float,
	height: float = 0.0
) -> Vector3:
	var absorb := absorb_factor(incoming.length(), quality, height)
	var flat_out := BallPhysics.planar(incoming) * (1.0 - absorb)
	var player_flat := BallPhysics.planar(player_velocity)
	if player_flat.length() > 0.5:
		flat_out = flat_out.lerp(player_flat * CARRY_FRACTION, 0.5)
	return Vector3(flat_out.x, incoming.y * VERTICAL_KEEP, flat_out.z)


## Whether a ball is travelling toward the player.
##
## A ball leaving a strike looks identical in speed to a pass arriving, and must
## not be trapped: the direction is the only thing that tells them apart. Pure,
## because this decision has to be exact in a test without a physics step.
static func is_approaching(
	ball_velocity: Vector3,
	ball_position: Vector3,
	player_position: Vector3
) -> bool:
	var offset := BallPhysics.planar(ball_position - player_position)
	if offset.length_squared() < 0.0001:
		return false
	if ball_velocity.length_squared() < 0.0001:
		return false
	return ball_velocity.normalized().dot(offset.normalized()) < -0.2


## Whether this ball is close enough to be controlled at all. A high ball is
## controlled by the chest, so the reach is the same but the quality is not.
static func can_control(distance: float, reach: float) -> bool:
	return distance <= reach
