class_name PlayerController
extends Node
## Human control for one player.
##
## Reads intent from InputManager and turns it into motor commands and ball
## actions. It holds no state about the match, which is what allows the same
## player scene to be driven by an AI node instead: the AI calls the same
## BallInteraction methods with the same arguments.
##
## Aim follows the direction the player is holding. The body only turns when it
## moves, so standing still with a direction held aims a pass that way without
## spinning on the spot.

## Seconds of holding the button that add up to a full-power shot.
const FULL_SHOT_CHARGE_SECONDS := 0.9
## Seconds of holding the button that add up to a long pass.
const FULL_PASS_CHARGE_SECONDS := 0.7
## The shortest pass a tap can make: a charge never goes below this.
const TAP_CHARGE := 0.25
## Input magnitude from which a held direction is used as the aim.
const AIM_THRESHOLD := 0.3

var _motor: PlayerMotor
var _interaction: BallInteraction
var _charge := 0.0
var _charging := false
var _pass_charge := 0.0
var _pass_charging := false


func _ready() -> void:
	_motor = get_parent() as PlayerMotor


func setup(motor: PlayerMotor, interaction: BallInteraction) -> void:
	_motor = motor
	_interaction = interaction


func _physics_process(delta: float) -> void:
	if _motor == null:
		return

	var move := InputManager.read_move()
	var intent := Vector3(move.x, 0.0, move.y)
	_motor.command_move(intent, InputManager.is_down(&"sprint"))
	_update_shot(delta, intent)
	_update_pass(delta, intent)


## Current shot charge in 0..1, exposed for the HUD.
func charge_ratio() -> float:
	return _charge


## Current pass charge in 0..1, exposed for the HUD.
func pass_charge_ratio() -> float:
	return _pass_charge


func _update_shot(delta: float, intent: Vector3) -> void:
	if _interaction == null:
		_charge = 0.0
		_charging = false
		return

	if InputManager.is_down(&"shoot"):
		_charging = true
		_charge = minf(_charge + delta / FULL_SHOT_CHARGE_SECONDS, 1.0)
	elif _charging:
		_charging = false
		_interaction.try_kick(_charge, _aim(intent))
		_charge = 0.0


func _update_pass(delta: float, intent: Vector3) -> void:
	if _interaction == null:
		_pass_charge = 0.0
		_pass_charging = false
		return

	if InputManager.is_down(&"pass"):
		_pass_charging = true
		_pass_charge = minf(_pass_charge + delta / FULL_PASS_CHARGE_SECONDS, 1.0)
	elif _pass_charging:
		_pass_charging = false
		_interaction.try_pass(maxf(_pass_charge, TAP_CHARGE), _aim(intent))
		_pass_charge = 0.0


## Held direction, or zero so the ball action falls back to the body's facing.
func _aim(intent: Vector3) -> Vector3:
	if BallPhysics.planar(intent).length() > AIM_THRESHOLD:
		return intent
	return Vector3.ZERO
