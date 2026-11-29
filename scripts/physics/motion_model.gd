class_name MotionModel
extends RefCounted
## Kinematic model for an outfield player's locomotion.
##
## This is deliberately separated from the node that moves the character. The
## model answers one question — "given my current velocity and what I want to
## do, what is my velocity one step later?" — and knows nothing about the scene
## tree, collisions or input. That keeps the feel of running tunable and makes
## it measurable in unit tests.
##
## Three behaviours, in order of importance for how a player feels:
##
## 1. Acceleration and deceleration are finite. A player takes time to reach top
##    speed and time to stop; neither is instant.
## 2. Turning costs speed. Changing direction sharply is slower than running in
##    a straight line, which is what stops the classic "strafe-dribble" feel.
## 3. Sprinting raises the target speed, not the acceleration, so sprinting is a
##    commitment rather than a free boost.

## Top speed when sprinting, in m/s.
var max_speed := 8.2
## Rate of change of speed while accelerating, in m/s^2.
var acceleration := 14.0
## Rate of change of speed while braking or when there is no input.
var deceleration := 22.0
## Below this planar speed the turning penalty is ignored, so a standing player
## can set off in any direction without a "tax".
var turn_penalty_floor := 0.6
## Fraction of target speed lost when turning completely around (0 = none).
var turn_penalty := 0.5


## Fraction of the requested speed actually used, based on how much the current
## heading differs from the requested one.
func speed_scale(current_velocity: Vector3, wish_direction: Vector3) -> float:
	var planar := Vector3(current_velocity.x, 0.0, current_velocity.z)
	if planar.length() < turn_penalty_floor:
		return 1.0
	var wish := Vector3(wish_direction.x, 0.0, wish_direction.z)
	if wish.length_squared() < 0.0001:
		return 1.0
	var alignment := planar.normalized().dot(wish.normalized())
	# alignment: 1 = same direction, 0 = perpendicular, -1 = reversed.
	var turn_amount := clampf((1.0 - alignment) * 0.5, 0.0, 1.0)
	return 1.0 - turn_penalty * turn_amount


## One simulation step. Returns the new velocity.
##
## `wish_direction` is a horizontal direction, not necessarily normalised; its
## length is treated as a throttle in 0..1. `wish_speed` is the speed the caller
## wants for a full-throttle input (jog or sprint).
func step(velocity: Vector3, wish_direction: Vector3, wish_speed: float, delta: float) -> Vector3:
	if delta <= 0.0:
		return velocity
	var wish := Vector3(wish_direction.x, 0.0, wish_direction.z)
	var throttle := clampf(wish.length(), 0.0, 1.0)
	var planar := Vector3(velocity.x, 0.0, velocity.z)

	if throttle <= 0.0001:
		var braked := planar.move_toward(Vector3.ZERO, deceleration * delta)
		return Vector3(braked.x, velocity.y, braked.z)

	wish = wish.normalized()
	var target_speed := clampf(wish_speed, 0.0, max_speed) * throttle * speed_scale(velocity, wish)
	var target := wish * target_speed
	var moved := planar.move_toward(target, acceleration * delta)
	return Vector3(moved.x, velocity.y, moved.z)
