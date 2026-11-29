class_name HumanoidAnimation
extends RefCounted
## Turns gait data into real Animation clips.
##
## The clips are ordinary `Animation` resources inside an `AnimationLibrary`, so
## when licensed or authored clips arrive (Mixamo, Blender, glTF) they replace
## this builder and nothing above it changes: the AnimationController only ever
## refers to a clip by name on the blend axis.
##
## Track format
## ------------
## A bone track is `Skeleton3D:<bone>` with **exactly one subname**, and the
## track *type* says which channel it drives (`TYPE_ROTATION_3D`,
## `TYPE_POSITION_3D`, `TYPE_SCALE_3D`). Writing `bone:property` — two
## subnames — is not a bone track at all: the mixer reads the path as a resource
## property, finds nothing and drops the track without an error. That is how a
## character can end up perfectly still while "animating".
##
## The only position track targets the `root` bone. That is deliberate: root sits
## at the origin, so its position means the same thing whether the engine treats
## a pose as the bone's local transform or as an offset from rest.
##
## Blend points are not decoration
## -------------------------------
## Every clip is authored with `stride / cycle == speed`, so at its own blend
## position the feet advance with the ground. The sampler below is a pure
## function, which is what makes that checkable in a headless test.

## Keys per cycle. Sixteen is smooth at every gait and cheap to generate.
const SAMPLES := 16

## Bones the gait poses. `root` is handled separately by the bob track.
const ANIMATED_BONES := [
	"hips", "spine", "chest", "head",
	"upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r",
	"upperleg_l", "upperleg_r", "lowerleg_l", "lowerleg_r",
	"foot_l", "foot_r",
]


## The name a clip takes inside an AnimationPlayer's animation library.
static func library_key(library_name: StringName, clip_id: StringName) -> StringName:
	return StringName("%s/%s" % [String(library_name), String(clip_id)])


## Build one library holding one clip per gait.
##
## `skeleton_track_root` is the skeleton's node path *relative to the
## AnimationPlayer's root node*, e.g. `Character/Skeleton`.
static func build_library(gaits: Array[HumanoidGait], skeleton_track_root: String) -> AnimationLibrary:
	var library := AnimationLibrary.new()
	for gait in gaits:
		library.add_animation(StringName(String(gait.id)), HumanoidAnimation.build_clip(gait, skeleton_track_root))
	for action in ACTION_CLIPS:
		library.add_animation(
			StringName(String(action)),
			HumanoidAnimation.build_action_clip(action, skeleton_track_root)
		)
	return library


## Build a single looping clip for one gait.
static func build_clip(gait: HumanoidGait, skeleton_track_root: String) -> Animation:
	var animation := Animation.new()
	animation.length = gait.cycle
	animation.loop_mode = Animation.LOOP_LINEAR

	for bone_name in ANIMATED_BONES:
		var track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, NodePath("%s:%s" % [skeleton_track_root, bone_name]))
		animation.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
		for sample in range(SAMPLES + 1):
			var phase := float(sample) / float(SAMPLES)
			animation.rotation_track_insert_key(
				track,
				gait.cycle * phase,
				Quaternion.from_euler(HumanoidAnimation.sample_bone_rotation(gait, bone_name, phase))
			)

	var bob_track := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(bob_track, NodePath("%s:%s" % [skeleton_track_root, HumanoidRig.BONE_ROOT]))
	for sample in range(SAMPLES + 1):
		var phase := float(sample) / float(SAMPLES)
		animation.position_track_insert_key(
			bob_track,
			gait.cycle * phase,
			Vector3(0.0, HumanoidAnimation.sample_bob(gait, phase), 0.0)
		)

	return animation


## One-shot action clips, played over locomotion by the AnimationController.
##
## These exist for the same reason the gaits do: the repository has no licensed
## animation, and an action that is never played cannot be seen to work. When
## authored clips arrive they replace these entries and nothing above changes —
## the controller only asks for a clip by name.
const ACTION_CLIPS: Array[StringName] = [&"pass", &"shoot", &"receive", &"balance"]

const ACTION_DURATIONS := {
	&"pass": 0.45,
	&"shoot": 0.78,
	&"receive": 0.50,
	&"balance": 0.60,
}


## Length of one action clip, in seconds.
static func action_duration(clip_name: StringName) -> float:
	var duration: Variant = ACTION_DURATIONS.get(clip_name, 0.5)
	return float(duration)


## Poses of one action: bone -> [[phase, rotation], ...] with phase in 0..1.
##
## Written as key poses rather than a formula because that is what an action is:
## a windup, a strike and a recovery, each at its own moment. Running and
## walking are periodic and come from HumanoidGait; an action is not.
static func action_bone_keys(clip_name: StringName) -> Dictionary:
	match clip_name:
		&"pass":
			return {
				"upperleg_r": [[0.0, Vector3(0.12, 0.0, 0.0)], [0.22, Vector3(-0.50, 0.0, 0.0)], [0.50, Vector3(0.75, 0.0, 0.0)], [1.0, Vector3(0.12, 0.0, 0.0)]],
				"lowerleg_r": [[0.0, Vector3(-0.12, 0.0, 0.0)], [0.22, Vector3(-0.80, 0.0, 0.0)], [0.50, Vector3(-0.06, 0.0, 0.0)], [1.0, Vector3(-0.12, 0.0, 0.0)]],
				"foot_r": [[0.0, Vector3(0.05, 0.0, 0.0)], [0.22, Vector3(-0.20, 0.0, 0.0)], [0.50, Vector3(0.25, 0.0, 0.0)], [1.0, Vector3(0.05, 0.0, 0.0)]],
				"spine": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.28, Vector3(0.06, 0.22, 0.0)], [0.55, Vector3(0.08, -0.18, 0.0)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"chest": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.28, Vector3(0.02, 0.16, 0.0)], [0.55, Vector3(0.04, -0.14, 0.0)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"hips": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.30, Vector3(0.0, 0.18, 0.0)], [0.60, Vector3(0.0, -0.12, 0.0)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"upperarm_l": [[0.0, Vector3(0.10, 0.0, 0.09)], [0.28, Vector3(0.45, 0.0, 0.18)], [0.55, Vector3(-0.30, 0.0, 0.12)], [1.0, Vector3(0.10, 0.0, 0.09)]],
				"upperarm_r": [[0.0, Vector3(-0.10, 0.0, -0.09)], [0.28, Vector3(-0.35, 0.0, -0.15)], [0.55, Vector3(0.35, 0.0, -0.10)], [1.0, Vector3(-0.10, 0.0, -0.09)]],
			}
		&"shoot":
			return {
				"upperleg_r": [[0.0, Vector3(0.10, 0.0, 0.0)], [0.30, Vector3(-0.85, 0.0, 0.0)], [0.55, Vector3(1.00, 0.0, 0.0)], [0.80, Vector3(0.50, 0.0, 0.0)], [1.0, Vector3(0.10, 0.0, 0.0)]],
				"lowerleg_r": [[0.0, Vector3(-0.12, 0.0, 0.0)], [0.30, Vector3(-1.40, 0.0, 0.0)], [0.55, Vector3(-0.10, 0.0, 0.0)], [0.80, Vector3(-0.50, 0.0, 0.0)], [1.0, Vector3(-0.12, 0.0, 0.0)]],
				"foot_r": [[0.0, Vector3(0.05, 0.0, 0.0)], [0.30, Vector3(-0.35, 0.0, 0.0)], [0.55, Vector3(0.30, 0.0, 0.0)], [1.0, Vector3(0.05, 0.0, 0.0)]],
				"upperleg_l": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.30, Vector3(0.20, 0.0, 0.0)], [0.55, Vector3(-0.15, 0.0, 0.0)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"spine": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.32, Vector3(0.10, 0.30, 0.0)], [0.60, Vector3(-0.12, -0.25, 0.0)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"chest": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.32, Vector3(0.05, 0.22, 0.0)], [0.60, Vector3(-0.06, -0.18, 0.0)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"head": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.32, Vector3(-0.05, -0.10, 0.0)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"hips": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.35, Vector3(0.0, 0.25, 0.0)], [0.60, Vector3(0.0, -0.15, 0.0)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"upperarm_l": [[0.0, Vector3(0.10, 0.0, 0.09)], [0.32, Vector3(0.80, 0.0, 0.30)], [0.60, Vector3(-0.45, 0.0, 0.15)], [1.0, Vector3(0.10, 0.0, 0.09)]],
				"upperarm_r": [[0.0, Vector3(-0.10, 0.0, -0.09)], [0.32, Vector3(-0.70, 0.0, -0.25)], [0.60, Vector3(0.40, 0.0, -0.12)], [1.0, Vector3(-0.10, 0.0, -0.09)]],
			}
		&"receive":
			return {
				"upperleg_l": [[0.0, Vector3(0.0, 0.0, 0.03)], [0.40, Vector3(0.28, 0.0, 0.05)], [1.0, Vector3(0.0, 0.0, 0.03)]],
				"upperleg_r": [[0.0, Vector3(0.0, 0.0, -0.03)], [0.40, Vector3(0.28, 0.0, -0.05)], [1.0, Vector3(0.0, 0.0, -0.03)]],
				"lowerleg_l": [[0.0, Vector3(-0.15, 0.0, 0.0)], [0.40, Vector3(-0.75, 0.0, 0.0)], [1.0, Vector3(-0.15, 0.0, 0.0)]],
				"lowerleg_r": [[0.0, Vector3(-0.15, 0.0, 0.0)], [0.40, Vector3(-0.75, 0.0, 0.0)], [1.0, Vector3(-0.15, 0.0, 0.0)]],
				"spine": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.40, Vector3(0.12, 0.0, 0.0)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"chest": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.40, Vector3(0.08, 0.0, 0.0)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"head": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.40, Vector3(-0.08, 0.0, 0.0)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"upperarm_l": [[0.0, Vector3(0.10, 0.0, 0.09)], [0.40, Vector3(0.25, 0.0, 0.55)], [1.0, Vector3(0.10, 0.0, 0.09)]],
				"upperarm_r": [[0.0, Vector3(-0.10, 0.0, -0.09)], [0.40, Vector3(-0.25, 0.0, -0.55)], [1.0, Vector3(-0.10, 0.0, -0.09)]],
			}
		&"balance":
			return {
				"hips": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.30, Vector3(0.0, 0.0, -0.20)], [0.70, Vector3(0.0, 0.0, 0.12)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"spine": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.30, Vector3(0.04, 0.0, 0.15)], [0.70, Vector3(0.02, 0.0, -0.10)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"chest": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.30, Vector3(0.0, 0.0, -0.10)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"upperleg_l": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.30, Vector3(0.18, 0.0, 0.05)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"upperleg_r": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.30, Vector3(-0.12, 0.0, -0.05)], [1.0, Vector3(0.0, 0.0, 0.0)]],
				"upperarm_l": [[0.0, Vector3(0.10, 0.0, 0.09)], [0.30, Vector3(0.50, 0.0, 0.90)], [0.70, Vector3(0.20, 0.0, 0.30)], [1.0, Vector3(0.10, 0.0, 0.09)]],
				"upperarm_r": [[0.0, Vector3(-0.10, 0.0, -0.09)], [0.30, Vector3(-0.50, 0.0, -0.90)], [0.70, Vector3(-0.20, 0.0, -0.30)], [1.0, Vector3(-0.10, 0.0, -0.09)]],
			}
		_:
			return {}


## Vertical offset of the whole body during an action: [[phase, metres], ...].
##
## Crouching to receive, planting the standing leg before a strike and dipping
## into a turn are most of what makes an action read as weight rather than a
## limb waving.
static func action_bob_keys(clip_name: StringName) -> Array:
	match clip_name:
		&"pass":
			return [[0.0, 0.0], [0.28, -0.03], [1.0, 0.0]]
		&"shoot":
			return [[0.0, 0.0], [0.35, -0.05], [0.60, -0.015], [1.0, 0.0]]
		&"receive":
			return [[0.0, 0.0], [0.40, -0.09], [1.0, 0.0]]
		&"balance":
			return [[0.0, 0.0], [0.30, -0.035], [1.0, 0.0]]
		_:
			return []


## Build one one-shot action clip.
##
## `loop_mode` is NONE on purpose: an action has an end, and the one-shot node
## that plays it fades back to locomotion on its own.
static func build_action_clip(clip_name: StringName, skeleton_track_root: String) -> Animation:
	var duration := HumanoidAnimation.action_duration(clip_name)
	var animation := Animation.new()
	animation.length = duration
	animation.loop_mode = Animation.LOOP_NONE

	var keys := HumanoidAnimation.action_bone_keys(clip_name)
	for bone_name in keys:
		var track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(
			track, NodePath("%s:%s" % [skeleton_track_root, String(bone_name)])
		)
		animation.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
		var bone_keys: Array = keys[bone_name]
		for entry in bone_keys:
			var key: Array = entry
			var rotation: Vector3 = key[1]
			animation.rotation_track_insert_key(
				track, duration * float(key[0]), Quaternion.from_euler(rotation)
			)

	var bob := HumanoidAnimation.action_bob_keys(clip_name)
	if not bob.is_empty():
		var bob_track := animation.add_track(Animation.TYPE_POSITION_3D)
		animation.track_set_path(
			bob_track, NodePath("%s:%s" % [skeleton_track_root, HumanoidRig.BONE_ROOT])
		)
		for entry in bob:
			var key: Array = entry
			animation.position_track_insert_key(
				bob_track, duration * float(key[0]), Vector3(0.0, float(key[1]), 0.0)
			)

	return animation


## Bone rotation at `phase` of an action, for tests and for the debug overlay.
static func sample_action_bone(clip_name: StringName, bone_name: String, phase: float) -> Vector3:
	var keys := HumanoidAnimation.action_bone_keys(clip_name)
	if not keys.has(bone_name):
		return Vector3.ZERO
	var bone_keys: Array = keys[bone_name]
	return HumanoidAnimation._interpolate_keys(bone_keys, phase)


## Linear interpolation across a bone's key poses, clamped at both ends.
static func _interpolate_keys(bone_keys: Array, phase: float) -> Vector3:
	if bone_keys.is_empty():
		return Vector3.ZERO
	var first: Array = bone_keys[0]
	var first_value: Vector3 = first[1]
	if phase <= float(first[0]):
		return first_value

	for index in range(1, bone_keys.size()):
		var previous: Array = bone_keys[index - 1]
		var current: Array = bone_keys[index]
		var from_phase := float(previous[0])
		var to_phase := float(current[0])
		if phase <= to_phase:
			var span := maxf(to_phase - from_phase, 0.0001)
			var from_value: Vector3 = previous[1]
			var to_value: Vector3 = current[1]
			return from_value.lerp(to_value, clampf((phase - from_phase) / span, 0.0, 1.0))

	var last: Array = bone_keys[bone_keys.size() - 1]
	var last_value: Vector3 = last[1]
	return last_value


## Bone rotation at `phase` (0..1) of the gait cycle, in radians as Euler.
##
## A gait is two mirrored half-cycles: the left leg leads with the sine and the
## right follows half a cycle behind, arms swing opposite their own leg, and the
## torso counter-rotates. The knee flexes when the leg travels behind the body,
## which is what makes the swing read as a stride rather than a scissor.
static func sample_bone_rotation(gait: HumanoidGait, bone_name: String, phase: float) -> Vector3:
	var angle := TAU * phase
	var left := sin(angle)
	var right := sin(angle + PI)
	var double_swing := sin(angle * 2.0)

	match bone_name:
		"upperleg_l":
			return Vector3(gait.leg_swing * left, 0.0, gait.hip_roll)
		"upperleg_r":
			return Vector3(gait.leg_swing * right, 0.0, -gait.hip_roll)
		"lowerleg_l":
			return Vector3(-HumanoidAnimation._knee_flexion(gait, left), 0.0, 0.0)
		"lowerleg_r":
			return Vector3(-HumanoidAnimation._knee_flexion(gait, right), 0.0, 0.0)
		"foot_l":
			return Vector3(gait.leg_swing * left * 0.35, 0.0, 0.0)
		"foot_r":
			return Vector3(gait.leg_swing * right * 0.35, 0.0, 0.0)
		"upperarm_l":
			return Vector3(gait.arm_swing * right, 0.0, gait.arm_out)
		"upperarm_r":
			return Vector3(gait.arm_swing * left, 0.0, -gait.arm_out)
		"lowerarm_l", "lowerarm_r":
			return Vector3(-gait.elbow_bend, 0.0, 0.0)
		"hips":
			return Vector3(0.0, gait.torso_twist * 0.4 * left, gait.hip_roll * double_swing)
		"spine":
			return Vector3(gait.torso_lean, gait.torso_twist * left, 0.0)
		"chest":
			return Vector3(gait.torso_lean * 0.4, -gait.torso_twist * 0.6 * left, 0.0)
		"head":
			return Vector3(-gait.torso_lean * 0.6, -gait.torso_twist * 0.2 * left, 0.0)
		_:
			return Vector3.ZERO


## Vertical offset of the whole character at `phase`. Two bobs per cycle, and
## zero at the cycle boundaries so the clip loops without a jump.
static func sample_bob(gait: HumanoidGait, phase: float) -> float:
	return gait.bob * (0.5 - 0.5 * cos(TAU * phase * 2.0))


## Duration of the blend between two neighbouring gaits.
static func blended_cycle(first: HumanoidGait, second: HumanoidGait, weight: float) -> float:
	return lerpf(first.cycle, second.cycle, clampf(weight, 0.0, 1.0))


## Ground distance covered per cycle when two gaits are blended at `weight`,
## compared with the stride the blend actually represents. 0 is perfect, and a
## small value is the residual foot slide between two blend points.
##
## Only meaningful between two gaits that both have a stride: the idle clip has
## no step phase, so blending into walk introduces the stride rather than
## mismatching it.
static func blend_stride_error(first: HumanoidGait, second: HumanoidGait, weight: float) -> float:
	if first.speed < 0.001 or second.speed < 0.001:
		return 0.0
	var w := clampf(weight, 0.0, 1.0)
	var blended_speed := lerpf(first.speed, second.speed, w)
	var expected_stride := lerpf(first.stride, second.stride, w)
	if expected_stride < 0.0001:
		return 0.0
	var covered := blended_speed * HumanoidAnimation.blended_cycle(first, second, w)
	return absf(covered - expected_stride) / expected_stride


static func _knee_flexion(gait: HumanoidGait, leg_swing_value: float) -> float:
	# Always slightly bent, and flexed hard while the leg travels behind.
	var base := gait.knee_bend * 0.15
	var flex := gait.knee_bend * clampf(-leg_swing_value, 0.0, 1.0)
	return base + flex
