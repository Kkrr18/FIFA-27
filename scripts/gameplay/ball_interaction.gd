class_name BallInteraction
extends Node
## Everything a player can do to the ball, in one place.
##
## Kept as a component rather than folded into the controller so that the AI
## (stage 6) gets the same actions with the same reach and the same accuracy,
## instead of a parallel implementation that slowly drifts. If the AI can shoot
## from a position, so can the human.

## How far from the ball's centre a player can strike it, in metres.
@export var reach := 1.35
## Range at which a moving player pushes the ball ahead of them.
@export var close_control_reach := 1.1
## How strongly a touch adjusts the ball's velocity (0..1 of the difference).
@export var close_control_impulse := 0.35
## Seconds between touches, so the ball is nudged rather than glued.
@export var close_control_interval := 0.08
## Ground pass speed, in m/s.
@export var pass_power := 15.0

var _motor: PlayerMotor
var _ball: BallController
var _cooldown := 0.0


func setup(motor: PlayerMotor, ball: BallController) -> void:
	_motor = motor
	_ball = ball


func distance_to_ball() -> float:
	if _motor == null or _ball == null:
		return INF
	return _motor.global_position.distance_to(_ball.global_position)


func can_touch() -> bool:
	return distance_to_ball() <= reach


## Shoot at a charge in 0..1, interpolating power and loft between the given
## bounds. Returns false when the ball is out of reach.
func try_kick(charge: float, min_power: float, max_power: float, min_loft: float, max_loft: float) -> bool:
	if not can_touch():
		return false
	var ratio := clampf(charge, 0.0, 1.0)
	_ball.kick(_forward(), lerpf(min_power, max_power, ratio), lerpf(min_loft, max_loft, ratio), _strike_spin())
	return true


## A firm ground pass along the body's facing.
func try_pass() -> bool:
	if not can_touch():
		return false
	_ball.kick(_forward(), pass_power, 0.04, _strike_spin() * 0.5)
	return true


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_apply_close_control()


## Nudge the ball along when the player runs into it, which is what makes
## dribbling continuous instead of a sequence of discrete kicks.
func _apply_close_control() -> void:
	if _cooldown > 0.0 or _motor == null or _ball == null:
		return
	if distance_to_ball() > close_control_reach:
		return

	var planar_velocity := Vector3(_motor.velocity.x, 0.0, _motor.velocity.z)
	var speed := planar_velocity.length()
	if speed < 0.8:
		return

	var to_ball := _ball.global_position - _motor.global_position
	to_ball.y = 0.0
	if to_ball.length_squared() < 0.0001:
		return
	if planar_velocity.dot(to_ball.normalized()) <= 0.0:
		# Running away from the ball, not into it.
		return

	var ball_planar := Vector3(_ball.linear_velocity.x, 0.0, _ball.linear_velocity.z)
	var correction := planar_velocity * 1.15 - ball_planar
	_ball.apply_central_impulse(correction * BallPhysics.MASS * close_control_impulse)
	_cooldown = close_control_interval


## Sidespin from how the player is moving across the ball at the moment of
## contact: running right of centre curls the ball to the left, and vice versa.
func _strike_spin() -> Vector3:
	if _motor == null:
		return Vector3.ZERO
	var facing := _forward()
	var sideways := facing.cross(Vector3.UP).normalized()
	var lateral := _motor.velocity.dot(sideways)
	return Vector3.UP * clampf(lateral * 1.5, -8.0, 8.0)


func _forward() -> Vector3:
	if _motor == null:
		return Vector3.FORWARD
	return _motor.forward()
