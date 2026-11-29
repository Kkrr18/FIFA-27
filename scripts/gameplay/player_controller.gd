class_name PlayerController
extends Node
## Human control for one player.
##
## Reads intent from InputManager and turns it into motor commands and ball
## actions. It holds no state about the match, which is what allows the same
## player scene to be driven by an AI node instead.

## Charge time for a full-power shot, in seconds.
const FULL_CHARGE_SECONDS := 0.9
const MIN_SHOT_POWER := 9.0
const MAX_SHOT_POWER := 27.0
const MIN_SHOT_LOFT := 0.08
const MAX_SHOT_LOFT := 0.34

var _motor: PlayerMotor
var _interaction: BallInteraction
var _charge := 0.0
var _charging := false


func _ready() -> void:
	_motor = get_parent() as PlayerMotor


func setup(motor: PlayerMotor, interaction: BallInteraction) -> void:
	_motor = motor
	_interaction = interaction


func _physics_process(delta: float) -> void:
	if _motor == null:
		return

	var move := InputManager.read_move()
	_motor.command_move(Vector3(move.x, 0.0, move.y), InputManager.is_down(&"sprint"))
	_update_shot(delta)
	_update_pass()


## Current shot charge in 0..1, exposed for the HUD.
func charge_ratio() -> float:
	return _charge


func _update_shot(delta: float) -> void:
	if _interaction == null:
		_charge = 0.0
		_charging = false
		return

	if InputManager.is_down(&"shoot"):
		_charging = true
		_charge = minf(_charge + delta / FULL_CHARGE_SECONDS, 1.0)
	elif _charging:
		_charging = false
		_interaction.try_kick(_charge, MIN_SHOT_POWER, MAX_SHOT_POWER, MIN_SHOT_LOFT, MAX_SHOT_LOFT)
		_charge = 0.0


func _update_pass() -> void:
	if _interaction == null:
		return
	if InputManager.just_pressed(&"pass"):
		_interaction.try_pass()
