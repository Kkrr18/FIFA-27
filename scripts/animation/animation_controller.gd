class_name AnimationController
extends Node
## Drives the character's animation from the real movement of its body.
##
## It reads the body's actual velocity — not the input, not the intent — so the
## legs always describe what is really happening: accelerations, braking and
## direction changes included. Two outputs:
##
## * **Blend position.** The speed in m/s is fed straight into a blend space of
##   idle/walk/run/sprint, smoothed so a sudden stop does not snap the pose.
## * **Lean.** The visual root tilts forward with speed and further while
##   accelerating, back while braking. This is the part that makes acceleration
##   visible rather than something you can only feel in the controls.
##
## The node is deliberately ignorant of PlayerMotor, the AI and the match: any
## CharacterBody3D with a Skeleton3D and an AnimationPlayer can be driven by it.

## Name the animation library is registered under; clips are `humanoid/idle`…
const LIBRARY_NAME := &"humanoid"
## Blend space parameter exposed by an AnimationTree whose root is a blend space.
const BLEND_PARAMETER := &"parameters/blend_position"

@export var character_path: NodePath = ^"../Character"
@export var skeleton_path: NodePath = ^"../Character/Skeleton"
@export var animation_player_path: NodePath = ^"../AnimationPlayer"
@export var animation_tree_path: NodePath = ^"../AnimationTree"

## Speed treated as a full sprint when computing the lean, in m/s.
@export var reference_speed := 8.2
## How quickly the blend follows the speed. Higher is snappier.
@export var blend_smoothing := 12.0
## How quickly the lean follows its target.
@export var lean_smoothing := 8.0
## Maximum forward lean at top speed, in degrees.
@export var max_lean_degrees := 5.0

var _body: CharacterBody3D
var _character: Node3D
var _skeleton: Skeleton3D
var _animation_player: AnimationPlayer
var _animation_tree: AnimationTree
var _blend_space: AnimationNodeBlendSpace1D
var _gaits: Array[HumanoidGait] = []

var _blend := 0.0
var _lean_degrees := 0.0
var _previous_speed := 0.0
var _configured := false


func _ready() -> void:
	setup()


## Build the clips and the blend tree. Idempotent, and callable directly: the
## animation pipeline can then be verified headlessly without depending on when
## the engine fires `_ready`.
func setup() -> void:
	if _configured:
		return
	_configured = true
	add_to_group("animation_controller")

	_body = get_parent() as CharacterBody3D
	_character = get_node_or_null(character_path) as Node3D
	_skeleton = get_node_or_null(skeleton_path) as Skeleton3D
	_animation_player = get_node_or_null(animation_player_path) as AnimationPlayer
	_animation_tree = get_node_or_null(animation_tree_path) as AnimationTree

	if _body == null or _skeleton == null or _animation_player == null or _animation_tree == null:
		push_error("AnimationController: body, skeleton, AnimationPlayer or AnimationTree is missing")
		set_physics_process(false)
		return

	_build_library()
	_build_tree()


func is_configured() -> bool:
	return _configured


func _physics_process(delta: float) -> void:
	if _blend_space == null:
		return

	var speed := planar_speed(_body.velocity)
	_blend = lerpf(_blend, clampf(speed, 0.0, _blend_space.max_space), smoothing(blend_smoothing, delta))
	_animation_tree.set(BLEND_PARAMETER, _blend)

	_update_lean(speed, delta)


## Current blend position on the speed axis, in m/s. Read by the debug overlay.
func blend_value() -> float:
	return _blend


## Current lean applied to the visual root, in degrees.
func lean_degrees() -> float:
	return _lean_degrees


func gaits() -> Array[HumanoidGait]:
	return _gaits


func blend_space() -> AnimationNodeBlendSpace1D:
	return _blend_space


func animation_tree() -> AnimationTree:
	return _animation_tree


## Lean angle in degrees for a given speed and acceleration.
##
## Negative leans forward. Speed contributes the bulk; acceleration adds to it so
## a burst reads as effort, and braking (negative acceleration) tips the body
## back. Pure and static so it can be tested without a scene.
static func compute_lean(speed: float, max_speed: float, acceleration: float, max_degrees: float) -> float:
	var speed_ratio := clampf(speed / maxf(max_speed, 0.001), 0.0, 1.0)
	var speed_lean := -max_degrees * speed_ratio
	var acceleration_ratio := clampf(acceleration / 20.0, -1.0, 1.0)
	var acceleration_lean := -max_degrees * 0.4 * acceleration_ratio
	return speed_lean + acceleration_lean


## Frame-rate independent smoothing factor.
static func smoothing(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


static func planar_speed(velocity: Vector3) -> float:
	return Vector3(velocity.x, 0.0, velocity.z).length()


func _update_lean(speed: float, delta: float) -> void:
	var acceleration := (speed - _previous_speed) / maxf(delta, 0.0001)
	_previous_speed = speed
	var target := compute_lean(speed, reference_speed, acceleration, max_lean_degrees)
	_lean_degrees = lerpf(_lean_degrees, target, smoothing(lean_smoothing, delta))
	if _character != null:
		_character.rotation.x = deg_to_rad(_lean_degrees)


func _build_library() -> void:
	_gaits = HumanoidGait.default_gaits()
	var library := HumanoidAnimation.build_library(_gaits, _skeleton_track_root())
	if _animation_player.has_animation_library(LIBRARY_NAME):
		_animation_player.remove_animation_library(LIBRARY_NAME)
	_animation_player.add_animation_library(LIBRARY_NAME, library)


func _build_tree() -> void:
	_blend_space = AnimationNodeBlendSpace1D.new()
	_blend_space.min_space = 0.0
	_blend_space.max_space = _max_gait_speed()
	# `sync` keeps every clip on the same normalised phase, so blending slides
	# between poses instead of scrubbing one clip against another. Set through
	# `set()` so a missing property cannot abort the whole setup.
	_blend_space.set(&"sync", true)

	for gait in _gaits:
		var animation_node := AnimationNodeAnimation.new()
		animation_node.animation = HumanoidAnimation.library_key(LIBRARY_NAME, gait.id)
		_blend_space.add_blend_point(animation_node, gait.speed)

	_animation_tree.tree_root = _blend_space
	_animation_tree.anim_player = _animation_tree.get_path_to(_animation_player)
	_animation_tree.active = true

	# The tree publishes its parameters a frame after the root is set, so check
	# once that has happened rather than warning on startup every time.
	_validate_blend_parameter.call_deferred()


## The skeleton's node path relative to the AnimationPlayer's root node. Derived
## rather than hardcoded, so moving the character inside the scene cannot leave
## the tracks pointing at nothing.
func _skeleton_track_root() -> String:
	var root_node := _animation_player.get_node_or_null(_animation_player.root_node)
	if root_node == null:
		return String(_skeleton.name)
	return String(root_node.get_path_to(_skeleton))


func _max_gait_speed() -> float:
	var maximum := 0.0
	for gait in _gaits:
		maximum = maxf(maximum, gait.speed)
	return maximum


## Report loudly if the tree does not expose the blend parameter, because the
## failure mode would otherwise be silent: the character would animate at rest
## while running.
func _validate_blend_parameter() -> void:
	for entry in _animation_tree.get_property_list():
		var info: Dictionary = entry
		if String(info.get("name", "")) == String(BLEND_PARAMETER):
			return
	push_warning(
		"AnimationController: the AnimationTree does not expose '%s'. The blend will not drive the legs; check the tree root in the editor." % BLEND_PARAMETER
	)
