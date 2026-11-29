class_name KickModel
extends RefCounted
## Power, loft, aim and spin of a struck ball.
##
## How long the button was held and how good the player is both change what the
## ball does; this module is where that becomes numbers, so the same shot can be
## struck by a human controller today and by the AI in a later stage.
##
## The aim error is a deterministic hash of a counter, not a random number: a
## session is therefore reproducible, and a test can assert on the error instead
## of hoping the dice land nicely.

const MIN_SHOT_POWER := 9.0
const MAX_SHOT_POWER := 27.0
const MIN_SHOT_LOFT := 0.08
const MAX_SHOT_LOFT := 0.34
const MIN_PASS_POWER := 7.5
const MAX_PASS_POWER := 23.0
const MIN_PASS_LOFT := 0.03
const MAX_PASS_LOFT := 0.22
## Worst-case aim error, in radians, for a player with no accuracy at all.
const MAX_AIM_ERROR := 0.16
## Worst-case sidespin from a running strike, in rad/s.
const MAX_SPIN := 9.0
## Lateral speed that produces full sidespin, in m/s.
const FULL_SPIN_LATERAL := 6.0


## Shot speed for a charge in 0..1 and a shooting quality in 0..1.
##
## Quality does not replace charge: a poor striker can still hit a hard shot, and
## a great one still has to charge it.
static func shot_power(charge: float, quality: float) -> float:
	var effort := clampf(charge, 0.0, 1.0) * lerpf(0.85, 1.0, clampf(quality, 0.0, 1.0))
	return lerpf(MIN_SHOT_POWER, MAX_SHOT_POWER, clampf(effort, 0.0, 1.0))


## Shot launch angle for a charge in 0..1.
static func shot_loft(charge: float, quality: float) -> float:
	var effort := clampf(charge, 0.0, 1.0) * lerpf(0.9, 1.0, clampf(quality, 0.0, 1.0))
	return lerpf(MIN_SHOT_LOFT, MAX_SHOT_LOFT, clampf(effort, 0.0, 1.0))


## Ground pass speed for a charge in 0..1: a tap is a short pass, a hold is a
## long one.
static func pass_power(charge: float, quality: float) -> float:
	var effort := clampf(charge, 0.0, 1.0) * lerpf(0.85, 1.0, clampf(quality, 0.0, 1.0))
	return lerpf(MIN_PASS_POWER, MAX_PASS_POWER, clampf(effort, 0.0, 1.0))


static func pass_loft(charge: float, quality: float) -> float:
	var effort := clampf(charge, 0.0, 1.0) * lerpf(0.9, 1.0, clampf(quality, 0.0, 1.0))
	return lerpf(MIN_PASS_LOFT, MAX_PASS_LOFT, clampf(effort, 0.0, 1.0))


## Sidespin from how fast the player is travelling across the ball's line.
##
## Positive lateral speed (moving to the right of the aim) spins the ball so it
## curves left, and the other way around. A better striker puts less accidental
## spin on the ball.
static func lateral_spin(lateral_speed: float, quality: float) -> Vector3:
	var ratio := clampf(lateral_speed / FULL_SPIN_LATERAL, -1.0, 1.0)
	var gain := lerpf(1.0, 0.6, clampf(quality, 0.0, 1.0))
	return Vector3.UP * ratio * MAX_SPIN * gain


## Aim error in radians for a quality in 0..1 and a repeatable seed.
static func aim_error(quality: float, seed: int) -> float:
	var noise := noise01(seed) * 2.0 - 1.0
	return noise * MAX_AIM_ERROR * (1.0 - clampf(quality, 0.0, 1.0))


## Deterministic value in 0..1 from an integer seed.
##
## The classic sine hash: cheap, needs no state, and identical on every run and
## every platform for the same seed.
static func noise01(seed: int) -> float:
	var value := sin(float(seed) * 12.9898) * 43758.5453
	return value - floor(value)


## `facing` rotated by `error` radians about the vertical, flattened.
static func aimed_direction(facing: Vector3, error: float) -> Vector3:
	var flat := BallPhysics.planar(facing)
	if flat.length_squared() < 0.0001:
		flat = Vector3.FORWARD
	flat = flat.normalized()
	if absf(error) < 0.000001:
		return flat
	return (Basis(Vector3.UP, error) * flat).normalized()
