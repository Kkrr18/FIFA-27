class_name BroadcastCamera
extends Camera3D
## Television-style camera: stands on one touchline, tracks the action along the
## length of the pitch and keeps a fixed height.
##
## It is a follower, not a director. Later stages add the cut to a close angle on
## goals and replays; this node will keep the base broadcast framing.

## Fraction of the ball's X position the camera follows. Slightly below 1.0 so
## the far end of the pitch does not run off screen.
@export var tracking := 0.9
## Fraction of the focus's Z the camera follows, so the framing does not change
## when the play goes near a touchline.
@export var depth_tracking := 0.85
## Which touchline the camera stands on: -1 = the -Z side.
@export var side := -1.0
## Height above the grass, in metres.
@export var height := 16.0
## Distance from the middle of the pitch, in metres.
##
## Height and distance are the broadcast stand: a long lens from up there keeps
## a player big on screen without the distortion a close, low camera gives.
## Magnifying with the field of view (see the camera's `fov`) is what a
## television camera does; moving in close is what makes a body look wrong.
@export var distance := 26.0
## Higher is snappier. Applied as a frame-rate independent smoothing factor.
@export var position_smoothing := 4.0
@export var look_smoothing := 6.0
## Height of the point the camera aims at, above the focus node.
@export var look_height := 1.2

## Node the camera follows. Set by the MatchManager, or discovered on start.
var focus: Node3D

var _look_target := Vector3.ZERO
var _initialised := false


func _ready() -> void:
	add_to_group("match_camera")
	current = true


func _physics_process(delta: float) -> void:
	if focus == null:
		focus = get_tree().get_first_node_in_group("ball") as Node3D
		if focus == null:
			return

	var focus_position := focus.global_position
	var wanted := Vector3(
		focus_position.x * tracking,
		height,
		focus_position.z * depth_tracking + side * distance
	)
	var look := focus_position + Vector3(0.0, look_height, 0.0)

	if not _initialised:
		global_position = wanted
		_look_target = look
		_initialised = true

	global_position = global_position.lerp(wanted, _smoothing(position_smoothing, delta))
	_look_target = _look_target.lerp(look, _smoothing(look_smoothing, delta))

	if global_position.distance_squared_to(_look_target) > 0.01:
		look_at(_look_target, Vector3.UP)


## Exponential smoothing that behaves the same at any frame rate.
static func _smoothing(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)
