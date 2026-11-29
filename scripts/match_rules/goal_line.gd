class_name GoalLine
extends RefCounted
## Goal detection as pure geometry.
##
## The referee must never depend on how pretty the ball looks, so a goal is
## decided by the path the ball travelled between two physics steps, not by its
## position at one instant. At 60 Hz a ball struck at 30 m/s moves half a metre
## per step, which is enough to tunnel past a sampled test.
##
## Coordinate reminder (see PitchSpec): the home team attacks +X, so a ball
## crossing the plane at +X is an AWAY_GOAL — i.e. the away team concedes.

const NO_GOAL := -1
const AWAY_GOAL := 0
const HOME_GOAL := 1


## Which goal, if any, the ball crossed between two positions.
static func crossing(previous: Vector3, current: Vector3) -> int:
	if _crosses_goal_plane(previous, current, 1.0):
		return AWAY_GOAL
	if _crosses_goal_plane(previous, current, -1.0):
		return HOME_GOAL
	return NO_GOAL


## True when the segment `previous -> current` crosses the goal plane on `side`,
## coming from the pitch and ending beyond it, inside the mouth.
##
## The plane sits one ball radius beyond the goal line so the whole ball has to
## be over before a goal counts. Direction matters: a ball drifting back out of
## the net must not score a second time.
static func _crosses_goal_plane(previous: Vector3, current: Vector3, side: float) -> bool:
	var plane_x := side * (PitchSpec.HALF_LENGTH + BallPhysics.RADIUS)
	# Signed distance to the plane, positive pointing away from the pitch.
	var before := (previous.x - plane_x) * side
	var after := (current.x - plane_x) * side

	if before >= 0.0:
		# Starts outside the goal (already in the net, or behind the goal).
		return false
	if after < 0.0:
		# Never reaches the line.
		return false

	var t := before / (before - after)
	var point := previous.lerp(current, t)

	if absf(point.z) > PitchSpec.HALF_GOAL_WIDTH:
		return false
	if point.y > PitchSpec.GOAL_HEIGHT:
		return false
	return true
