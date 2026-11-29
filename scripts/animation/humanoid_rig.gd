class_name HumanoidRig
extends RefCounted
## The humanoid skeleton: bone table and construction.
##
## A real Skeleton3D with a standard humanoid hierarchy, built from one table so
## the rig can never disagree with itself between the mesh, the animation clips
## and the parts that hang off it. Positions are absolute, in metres, measured
## from the character origin at the feet — the same convention as PitchSpec, so
## a player is 1.78 m tall because the table says so.
##
## Every bone rest transform has an identity basis: bones carry position only,
## and all orientation comes from animation. That keeps the rig readable and
## means a gait is a set of plain rotations.
##
## Rest vs pose
## ------------
## Godot has two conventions for how a bone's `rest` and `pose` combine, and the
## difference decides whether an untouched rig stands up or collapses to the
## origin. Rather than guess, `build()` checks what the engine reports and, only
## if the pose is not already in rest, copies the rest into the pose. The
## result is identical under either convention, and `test_humanoid_rig` pins it.

## Root of the hierarchy. Rest at the origin so it can be animated for a
## vertical bob without ambiguity.
const BONE_ROOT := "root"
const BONE_HIPS := "hips"
const BONE_HEAD := "head"

## name, parent, absolute position in metres. Parents always appear first.
const BONES := [
	{"name": "root", "parent": "", "position": Vector3(0.0, 0.0, 0.0)},

	{"name": "hips", "parent": "root", "position": Vector3(0.0, 0.98, 0.0)},
	{"name": "spine", "parent": "hips", "position": Vector3(0.0, 1.10, 0.0)},
	{"name": "chest", "parent": "spine", "position": Vector3(0.0, 1.28, 0.0)},
	{"name": "neck", "parent": "chest", "position": Vector3(0.0, 1.46, 0.0)},
	{"name": "head", "parent": "neck", "position": Vector3(0.0, 1.56, 0.0)},

	{"name": "shoulder_l", "parent": "chest", "position": Vector3(0.07, 1.41, 0.0)},
	{"name": "upperarm_l", "parent": "shoulder_l", "position": Vector3(0.19, 1.41, 0.0)},
	{"name": "lowerarm_l", "parent": "upperarm_l", "position": Vector3(0.19, 1.15, 0.0)},
	{"name": "hand_l", "parent": "lowerarm_l", "position": Vector3(0.19, 0.93, 0.0)},

	{"name": "shoulder_r", "parent": "chest", "position": Vector3(-0.07, 1.41, 0.0)},
	{"name": "upperarm_r", "parent": "shoulder_r", "position": Vector3(-0.19, 1.41, 0.0)},
	{"name": "lowerarm_r", "parent": "upperarm_r", "position": Vector3(-0.19, 1.15, 0.0)},
	{"name": "hand_r", "parent": "lowerarm_r", "position": Vector3(-0.19, 0.93, 0.0)},

	{"name": "upperleg_l", "parent": "hips", "position": Vector3(0.10, 0.94, 0.0)},
	{"name": "lowerleg_l", "parent": "upperleg_l", "position": Vector3(0.10, 0.52, 0.0)},
	{"name": "foot_l", "parent": "lowerleg_l", "position": Vector3(0.10, 0.09, 0.0)},
	{"name": "toe_l", "parent": "foot_l", "position": Vector3(0.10, 0.03, -0.11)},

	{"name": "upperleg_r", "parent": "hips", "position": Vector3(-0.10, 0.94, 0.0)},
	{"name": "lowerleg_r", "parent": "upperleg_r", "position": Vector3(-0.10, 0.52, 0.0)},
	{"name": "foot_r", "parent": "lowerleg_r", "position": Vector3(-0.10, 0.09, 0.0)},
	{"name": "toe_r", "parent": "foot_r", "position": Vector3(-0.10, 0.03, -0.11)},
]


## Build the full hierarchy into `skeleton`, replacing anything already there.
static func build(skeleton: Skeleton3D) -> void:
	skeleton.clear_bones()

	var absolute := {}
	for entry in BONES:
		var bone: Dictionary = entry
		var bone_name: String = bone["name"]
		var parent_name: String = bone["parent"]
		var absolute_position: Vector3 = bone["position"]

		var index := skeleton.add_bone(bone_name)
		var parent_index := -1
		if not parent_name.is_empty():
			parent_index = skeleton.find_bone(parent_name)

		var local_position := absolute_position
		if parent_index >= 0:
			var parent_position: Vector3 = absolute[parent_name]
			local_position = absolute_position - parent_position
			skeleton.set_bone_parent(index, parent_index)

		skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, local_position))
		absolute[bone_name] = absolute_position

	HumanoidRig.ensure_rest_pose(skeleton)


## Make sure the skeleton stands in its rest pose.
##
## Godot's skeleton implementation either keeps the pose in rest already or
## starts it empty depending on how the bones were created; this detects which
## and repairs the second case. Idempotent: calling it twice changes nothing.
static func ensure_rest_pose(skeleton: Skeleton3D) -> void:
	var probe := skeleton.find_bone(BONE_HEAD)
	if probe < 0:
		return
	var rest_origin := skeleton.get_bone_global_rest(probe).origin
	var pose_origin := skeleton.get_bone_global_pose(probe).origin
	if pose_origin.distance_squared_to(rest_origin) < 0.000001:
		return

	for index in skeleton.get_bone_count():
		var rest := skeleton.get_bone_rest(index)
		skeleton.set_bone_pose_position(index, rest.origin)
		skeleton.set_bone_pose_rotation(index, rest.basis.get_rotation_quaternion())
		skeleton.set_bone_pose_scale(index, rest.basis.get_scale())


static func bone_index(skeleton: Skeleton3D, bone_name: String) -> int:
	return skeleton.find_bone(bone_name)


## Every bone name, in hierarchy order.
static func bone_names() -> Array[String]:
	var names: Array[String] = []
	for entry in BONES:
		var bone: Dictionary = entry
		names.append(String(bone["name"]))
	return names


## Absolute rest position of a bone, from the table (not from the engine).
static func bone_position(bone_name: String) -> Vector3:
	for entry in BONES:
		var bone: Dictionary = entry
		if String(bone["name"]) == bone_name:
			var position: Vector3 = bone["position"]
			return position
	return Vector3.ZERO
