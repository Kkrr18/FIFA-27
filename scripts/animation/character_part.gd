class_name CharacterPart
extends RefCounted
## One swappable piece of a character's body: a mesh hung on a bone.
##
## Parts are separated by layer so the three things that change independently —
## the body (skin), the kit and the hair — never have to be rebuilt together.
## A new kit is a new set of materials; a new head is a new scene in the
## HeadAnchor; neither touches the other.

enum Layer { BODY, KIT, HAIR }

## Identifier within the character, e.g. "thigh_l".
var part_name := ""
## Bone the part is attached to.
var bone_name := ""
## Offset from the bone origin, in metres, in bone space.
var offset := Vector3.ZERO
var layer: Layer = Layer.BODY
var mesh: Mesh
var material: Material


static func make(
	p_name: String,
	p_bone: String,
	p_mesh: Mesh,
	p_material: Material,
	p_offset := Vector3.ZERO,
	p_layer := Layer.BODY
) -> CharacterPart:
	var part := CharacterPart.new()
	part.part_name = p_name
	part.bone_name = p_bone
	part.mesh = p_mesh
	part.material = p_material
	part.offset = p_offset
	part.layer = p_layer
	return part
