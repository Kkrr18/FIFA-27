class_name BallInteraction
extends Node
## Everything a player can do to the ball: carry it, receive it, pass it, shoot.
##
## Kept as a component rather than folded into a controller so that the AI (stage
## 6) gets the same actions with the same reach and the same accuracy, instead
## of a parallel implementation that slowly drifts. If the AI can strike a ball
## from a position, so can the human. Nothing here reads input.
##
## Three touches, tried in this order every physics step:
##
## * **Receive** — a ball arriving faster than a walk is absorbed, once.
## * **Carry** — a ball within reach is corrected toward the point in front of
##   the feet, on a cadence, so it rolls and is caught again instead of sticking.
## * **Strike** — pass or shot, on request, after which the ball is on its own.
##
## The numbers behind all three live in pure modules (DribbleModel,
## ReceptionModel, KickModel) so they can be measured headlessly.

## A carry touch happened: the ball was nudged along. `distance` is metres from
## the player at the moment of contact.
signal touched(distance: float)
signal passed(power: float)
signal shot(power: float)
## A moving ball was brought under control. `speed` is the speed it arrived at.
signal received(speed: float)

## How far from the ball's centre a player can strike it, in metres.
@export var reach := 1.35
## Below this speed the player is standing still and does not carry the ball.
@export var carry_min_speed := 0.6
## Quality in 0..1 for each action. The data layer (PlayerAttributes, 0..99)
## fills these in a later stage; they are plain numbers here so the modules
## stay testable without a save file.
@export var control_quality := 0.7
@export var passing_quality := 0.75
@export var shooting_quality := 0.7
## Sprint speed of the player, for the carry distance and cadence.
@export var sprint_speed := 8.2
## Seconds after a strike before a carry touch is allowed again, so a pass is
## not immediately corrected by the same foot.
@export var strike_settle := 0.25

var _motor: PlayerMotor
var _ball: BallController
var _touch_timer := 0.0
var _touch_count := 0
var _strike_count := 0


func setup(motor: PlayerMotor, ball: BallController) -> void:
	_motor = motor
	_ball = ball


## Feed the action qualities from the player's attributes (0..1 each).
func set_qualities(control: float, passing: float, shooting: float) -> void:
	control_quality = clampf(control, 0.0, 1.0)
	passing_quality = clampf(passing, 0.0, 1.0)
	shooting_quality = clampf(shooting, 0.0, 1.0)


func distance_to_ball() -> float:
	if _motor == null or _ball == null:
		return INF
	return _motor.global_position.distance_to(_ball.global_position)


func can_touch() -> bool:
	return distance_to_ball() <= reach


## Carry touches since kickoff, for the debug overlay and the tests.
func touch_count() -> int:
	return _touch_count


func ball() -> BallController:
	return _ball


# --- Strikes ---------------------------------------------------------------


## Strike the ball with a charge in 0..1. `aim` is a world direction; zero aims
## along the body's facing.
func try_kick(charge: float, aim := Vector3.ZERO) -> bool:
	if not can_touch():
		return false
	_strike_count += 1
	var direction := KickModel.aimed_direction(
		_aim(aim), KickModel.aim_error(shooting_quality, _strike_count)
	)
	var power := KickModel.shot_power(charge, shooting_quality)
	var loft := KickModel.shot_loft(charge, shooting_quality)
	_ball.kick(direction, power, loft, _lateral_spin(shooting_quality))
	_touch_timer = strike_settle
	shot.emit(power)
	return true


## Ground pass with a charge in 0..1: a tap is short, a hold is long.
func try_pass(charge := 0.25, aim := Vector3.ZERO) -> bool:
	if not can_touch():
		return false
	_strike_count += 1
	var direction := KickModel.aimed_direction(
		_aim(aim), KickModel.aim_error(passing_quality, _strike_count)
	)
	var power := KickModel.pass_power(charge, passing_quality)
	var loft := KickModel.pass_loft(charge, passing_quality)
	_ball.kick(direction, power, loft, _lateral_spin(passing_quality) * 0.5)
	_touch_timer = strike_settle
	passed.emit(power)
	return true


# --- Touches ---------------------------------------------------------------


func _physics_process(delta: float) -> void:
	if _motor == null or _ball == null:
		return
	_touch_timer = maxf(_touch_timer - delta, 0.0)
	_try_receive()
	_try_carry()


## Absorb a ball that arrives under its own momentum.
##
## Only a ball actually coming toward the player is received: a ball leaving a
## strike looks identical in speed but is moving away, and must not be caught.
func _try_receive() -> void:
	var distance := distance_to_ball()
	if not ReceptionModel.can_control(distance, reach):
		return

	var incoming := _ball.linear_velocity
	var speed := incoming.length()
	if speed < ReceptionModel.RECEIVE_MIN_SPEED:
		return

	var approach := BallPhysics.planar(_ball.global_position - _motor.global_position)
	if approach.length_squared() < 0.0001:
		return
	if incoming.normalized().dot(approach.normalized()) > -0.2:
		return

	var height := _ball.global_position.y - BallPhysics.RADIUS
	var controlled := ReceptionModel.controlled_velocity(
		incoming, _motor.velocity, control_quality, height
	)
	_ball.impulse_to(controlled)
	_touch_timer = strike_settle
	received.emit(speed)


## Correct the ball toward the carry point, one touch at a time.
func _try_carry() -> void:
	if _touch_timer > 0.0:
		return
	var speed := _motor.get_planar_speed()
	if speed < carry_min_speed:
		return
	var facing := _motor.forward()
	var distance := distance_to_ball()

	# A ball behind the player is not dragged through their legs: the player has
	# to turn and go and get it.
	var to_ball := BallPhysics.planar(_ball.global_position - _motor.global_position)
	if to_ball.length_squared() < 0.0001:
		return
	if to_ball.normalized().dot(facing) < -0.3:
		return

	var target := DribbleModel.target_position(
		_motor.global_position, facing, speed, sprint_speed
	)
	var drift := DribbleModel.drift(_ball.global_position, target)
	if not DribbleModel.needs_touch(distance, drift):
		return

	var desired := DribbleModel.carry_velocity(
		_ball.global_position, _motor.global_position, _motor.velocity, facing, sprint_speed
	)
	_ball.apply_central_impulse(DribbleModel.touch_impulse(_ball.linear_velocity, desired))
	_touch_timer = DribbleModel.touch_interval(speed, sprint_speed)
	_touch_count += 1
	touched.emit(distance)


## Sidespin from how the player is moving across the strike direction: running
## right of the ball curls it left, and the other way around.
func _lateral_spin(quality: float) -> Vector3:
	if _motor == null:
		return Vector3.ZERO
	var facing := _motor.forward()
	var sideways := facing.cross(Vector3.UP).normalized()
	return KickModel.lateral_spin(_motor.velocity.dot(sideways), quality)


func _aim(aim: Vector3) -> Vector3:
	if BallPhysics.planar(aim).length_squared() > 0.04:
		return BallPhysics.planar(aim)
	return _motor.forward() if _motor != null else Vector3.FORWARD
