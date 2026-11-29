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
## Node name of the locomotion blend space inside the blend tree.
const LOCOMOTION_NODE := &"locomotion"
## One-shot actions, chained over the locomotion state.
const ACTION_NODES: Array[StringName] = [&"pass", &"shoot", &"receive", &"balance"]
## Suffix of the node holding each action's clip.
const CLIP_SUFFIX := "_clip"
## Blend space parameter: the tree nests the space under its node name.
const BLEND_PARAMETER := &"parameters/locomotion/blend_position"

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
var _last_action := &""
var _balance_cooldown := 0.0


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
	_request_balance(speed, acceleration, delta)


## Ask for the balance animation when the player brakes hard.
##
## This is the one action the character starts on its own, because nothing
## pressed a button: the body fights its own momentum. Rate-limited so a stop
## does not replay the clip every frame.
func _request_balance(speed: float, acceleration: float, delta: float) -> void:
	_balance_cooldown = maxf(_balance_cooldown - delta, 0.0)
	if _balance_cooldown > 0.0 or _configured == false:
		return
	if speed < 2.5 or acceleration > -12.0:
		return
	_balance_cooldown = 1.2
	play_action(&"balance")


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

	_animation_tree.tree_root = _build_blend_tree()
	_animation_tree.anim_player = _animation_tree.get_path_to(_animation_player)
	_animation_tree.active = true

	# The tree publishes its parameters a frame after the root is set, so check
	# once that has happened rather than warning on startup every time.
	_validate_blend_parameter.call_deferred()


## The tree: locomotion at the bottom, each action a one-shot layered over it.
##
## A one-shot node takes two inputs — `in` (the base to blend with) and `shot`
## (the clip to play once) — and reports through `parameters/<node>/request`.
## Chaining them means any action can play over locomotion, and an action that
## fires while another is playing interrupts it, which is what a player expects
## when they shoot while a pass animation is finishing.
func _build_blend_tree() -> AnimationNodeBlendTree:
	var blend_tree := AnimationNodeBlendTree.new()
	blend_tree.add_node(LOCOMOTION_NODE, _blend_space, Vector2(0.0, 0.0))

	var previous := StringName(LOCOMOTION_NODE)
	for action in ACTION_NODES:
		var clip_node := AnimationNodeAnimation.new()
		clip_node.animation = HumanoidAnimation.library_key(LIBRARY_NAME, action)
		var clip_node_name := StringName(String(action) + CLIP_SUFFIX)
		blend_tree.add_node(clip_node_name, clip_node, Vector2(0.0, 0.0))

		var one_shot := AnimationNodeOneShot.new()
		one_shot.fadein_time = 0.08
		one_shot.fadeout_time = 0.20
		blend_tree.add_node(action, one_shot, Vector2(0.0, 0.0))

		blend_tree.connect_node(action, 1, clip_node_name)
		blend_tree.connect_node(action, 0, previous)
		previous = action

	blend_tree.connect_node(&"output", 0, previous)
	return blend_tree


## Play a one-shot action over locomotion. Returns false if the action is not
## part of the character, so a typo fails visibly instead of silently.
func play_action(action: StringName) -> bool:
	if _animation_tree == null or not has_action(action):
		return false
	var parameter := action_request_parameter(action)
	if not _has_tree_parameter(parameter):
		push_warning("AnimationController: the tree has no '%s' parameter" % parameter)
		return false
	_animation_tree.set(parameter, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_last_action = action
	return true


## Parameter that fires one action, for the tests and the editor.
func action_request_parameter(action: StringName) -> String:
	return "parameters/%s/request" % String(action)


func has_action(action: StringName) -> bool:
	return ACTION_NODES.has(action)


## Last action requested, for the debug overlay.
func last_action() -> StringName:
	return _last_action


func _has_tree_parameter(parameter: String) -> bool:
	for entry in _animation_tree.get_property_list():
		var info: Dictionary = entry
		if String(info.get("name", "")) == parameter:
			return true
	return false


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
