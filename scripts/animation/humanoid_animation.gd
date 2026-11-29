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
