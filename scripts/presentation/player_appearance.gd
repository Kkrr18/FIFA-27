class_name PlayerAppearance
extends Node3D
## Assembles a player's visible body: skeleton, skin, kit, head and hair.
##
## The body is built once and stays put. Everything that a player can change
## appearance-wise is a separate slot:
##
## * **Kit** — shirt, shorts, socks and boots are their own materials; recolouring
##   them for a club is `set_kit()` and nothing is rebuilt.
## * **Head and hair** — owned by the HeadAnchor on the `head` bone. Swapping a
##   head frees one scene and attaches another; the body, the kit and the skeleton
##   are untouched.
##
## That split is what lets generated likenesses (`AI_PLAYER_GENERATOR`, a later
## stage) drop into a running player: they only have to be a scene.
##
## Visual only. Nothing in gameplay may read this node — PlayerMotor, the
## controller and the ball interaction do not know it exists.

signal head_attached(head: Node3D)

const DEFAULT_HEAD_SCENE := "res://scenes/players/parts/head_default.tscn"
const DEFAULT_HAIR_SCENE := "res://scenes/players/parts/hair_short.tscn"
const SKELETON_NAME := "Skeleton"

@export var skin_color := Color(0.76, 0.58, 0.43)
@export var hair_color := Color(0.16, 0.12, 0.09)
@export var shirt_color := Color(0.13, 0.33, 0.78)
@export var shorts_color := Color(0.95, 0.96, 0.97)
@export var socks_color := Color(0.13, 0.33, 0.78)
@export var boots_color := Color(0.08, 0.08, 0.09)

## The rig. Valid after `build()`.
var skeleton: Skeleton3D
## The head and hair socket. Valid after `build()`.
var head_anchor: HeadAnchor

var _built := false
var _parts: Array[CharacterPart] = []
var _part_nodes: Array[Node3D] = []
var _attachments := {}

var _skin_material: StandardMaterial3D
var _shirt_material: StandardMaterial3D
var _shorts_material: StandardMaterial3D
var _socks_material: StandardMaterial3D
var _boots_material: StandardMaterial3D


func _ready() -> void:
	build()


## Build the character. Idempotent, and callable outside the scene tree so the
## body can be assembled and inspected in a headless test.
func build() -> void:
	if _built:
		return
	_built = true

	skeleton = Skeleton3D.new()
	skeleton.name = SKELETON_NAME
	add_child(skeleton)
	HumanoidRig.build(skeleton)

	_build_head_anchor()
	_build_body()
	apply_default_head()


func is_built() -> bool:
	return _built


## Recolour the kit without rebuilding anything.
func set_kit(primary: Color, secondary: Color) -> void:
	shirt_color = primary
	socks_color = primary
	shorts_color = secondary
	if _shirt_material != null:
		_shirt_material.albedo_color = shirt_color
	if _socks_material != null:
		_socks_material.albedo_color = socks_color
	if _shorts_material != null:
		_shorts_material.albedo_color = shorts_color


func set_skin(color: Color) -> void:
	skin_color = color
	if _skin_material != null:
		_skin_material.albedo_color = skin_color


## Swap the head for another scene. The body is not touched.
func set_head_scene(scene: PackedScene) -> Node3D:
	if head_anchor == null:
		return null
	var piece := head_anchor.set_head_scene(scene)
	if piece != null:
		head_attached.emit(piece)
	return piece


## Swap the hair for another scene. The body and the head are not touched.
func set_hair_scene(scene: PackedScene) -> Node3D:
	if head_anchor == null:
		return null
	return head_anchor.set_hair_scene(scene)


func current_head() -> Node3D:
	return head_anchor.current_head() if head_anchor != null else null


func current_hair() -> Node3D:
	return head_anchor.current_hair() if head_anchor != null else null


## Number of body parts currently attached, for tests and diagnostics.
func part_count() -> int:
	return _part_nodes.size()


func parts() -> Array[CharacterPart]:
	return _parts


## Parts of one layer: the body, the kit or the hair.
func parts_of_layer(layer: CharacterPart.Layer) -> Array[CharacterPart]:
	var selected: Array[CharacterPart] = []
	for part in _parts:
		if part.layer == layer:
			selected.append(part)
	return selected


func apply_default_head() -> void:
	set_head_scene(load(DEFAULT_HEAD_SCENE) as PackedScene)
	set_hair_scene(load(DEFAULT_HAIR_SCENE) as PackedScene)


func _build_head_anchor() -> void:
	head_anchor = HeadAnchor.new()
	head_anchor.name = "HeadAnchor"
	skeleton.add_child(head_anchor)
	head_anchor.configure(HeadAnchor.HEAD_BONE)


func _build_body() -> void:
	_skin_material = HumanoidMeshFactory.material(skin_color, 0.75)
	_shirt_material = HumanoidMeshFactory.material(shirt_color, 0.7)
	_shorts_material = HumanoidMeshFactory.material(shorts_color, 0.7)
	_socks_material = HumanoidMeshFactory.material(socks_color, 0.8)
	_boots_material = HumanoidMeshFactory.material(boots_color, 0.45, 0.1)

	_parts = build_part_table(
		_skin_material, _shirt_material, _shorts_material, _socks_material, _boots_material
	)

	for part in _parts:
		var attachment := _attachment_for(part.bone_name)
		if attachment == null:
			push_warning("PlayerAppearance: no bone '%s' for part '%s'" % [part.bone_name, part.part_name])
			continue
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = part.part_name
		mesh_instance.mesh = part.mesh
		mesh_instance.material_override = part.material
		mesh_instance.position = part.offset
		attachment.add_child(mesh_instance)
		_part_nodes.append(mesh_instance)


## One attachment per bone, shared by every part on it: fewer nodes to update
## twenty-two times a frame, and a single place for the bone offset.
func _attachment_for(bone_name: String) -> BoneAttachment3D:
	if _attachments.has(bone_name):
		return _attachments[bone_name] as BoneAttachment3D
	if HumanoidRig.bone_index(skeleton, bone_name) < 0:
		return null

	var attachment := BoneAttachment3D.new()
	attachment.name = "Bone_%s" % bone_name
	skeleton.add_child(attachment)
	attachment.bone_name = bone_name
	_attachments[bone_name] = attachment
	return attachment


## The body layout, in metres, hung on the rig.
##
## Bone attachments rather than a skinned mesh: each limb is a separate piece on
## its own bone, which keeps body, kit and skin separable (the requirement) and
## costs no skinning on mobile. Real skinned characters arrive in stage 8 and
## replace these meshes, not this architecture.
static func build_part_table(
	skin: Material,
	shirt: Material,
	shorts: Material,
	socks: Material,
	boots: Material
) -> Array[CharacterPart]:
	var parts: Array[CharacterPart] = []

	parts.append(CharacterPart.make("pelvis", "hips", HumanoidMeshFactory.box(Vector3(0.30, 0.20, 0.22)), shorts, Vector3(0.0, 0.06, 0.0), CharacterPart.Layer.KIT))
	parts.append(CharacterPart.make("waist", "spine", HumanoidMeshFactory.capsule(0.145, 0.30), shirt, Vector3(0.0, 0.08, 0.0), CharacterPart.Layer.KIT))
	parts.append(CharacterPart.make("torso", "chest", HumanoidMeshFactory.capsule(0.165, 0.36), shirt, Vector3(0.0, 0.07, 0.0), CharacterPart.Layer.KIT))
	parts.append(CharacterPart.make("neck", "neck", HumanoidMeshFactory.capsule(0.05, 0.13), skin, Vector3(0.0, 0.04, 0.0), CharacterPart.Layer.BODY))

	for suffix in ["l", "r"]:
		var side: String = suffix
		parts.append(PlayerAppearance._limb_part("sleeve_%s" % side, "upperarm_%s" % side, HumanoidMeshFactory.capsule(0.058, 0.24), shirt, Vector3(0.0, -0.12, 0.0)))
		parts.append(PlayerAppearance._limb_part("forearm_%s" % side, "lowerarm_%s" % side, HumanoidMeshFactory.capsule(0.048, 0.22), skin, Vector3(0.0, -0.10, 0.0), CharacterPart.Layer.BODY))
		parts.append(PlayerAppearance._limb_part("hand_%s" % side, "hand_%s" % side, HumanoidMeshFactory.sphere(0.055), skin, Vector3(0.0, -0.045, 0.0), CharacterPart.Layer.BODY))
		parts.append(PlayerAppearance._limb_part("thigh_%s" % side, "upperleg_%s" % side, HumanoidMeshFactory.capsule(0.078, 0.40), shorts, Vector3(0.0, -0.20, 0.0)))
		parts.append(PlayerAppearance._limb_part("sock_%s" % side, "lowerleg_%s" % side, HumanoidMeshFactory.capsule(0.058, 0.36), socks, Vector3(0.0, -0.19, 0.0)))
		parts.append(PlayerAppearance._limb_part("boot_%s" % side, "foot_%s" % side, HumanoidMeshFactory.box(Vector3(0.11, 0.09, 0.26)), boots, Vector3(0.0, -0.045, -0.06)))

	return parts


static func _limb_part(
	part_name: String,
	bone_name: String,
	mesh: Mesh,
	material: Material,
	offset: Vector3,
	layer := CharacterPart.Layer.KIT
) -> CharacterPart:
	return CharacterPart.make(part_name, bone_name, mesh, material, offset, layer)
