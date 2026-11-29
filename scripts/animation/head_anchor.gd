class_name HeadAnchor
extends BoneAttachment3D
## The swappable head socket.
##
## Sits on the `head` bone and owns two independent slots: the head and the hair.
## Replacing either frees the old piece and attaches the new one; the body is not
## touched, rebuilt or reloaded. That is the whole point — player likenesses will
## be generated and swapped per player long after the body exists.
##
## The pieces it holds are ordinary Node3D scenes. When AI-generated heads arrive
## (`AI_PLAYER_GENERATOR`), they only have to be a scene with the right origin:
## nothing in this class or in the body changes.

signal head_changed(head: Node3D)
signal hair_changed(hair: Node3D)

const HEAD_BONE := "head"

var _head: Node3D
var _hair: Node3D


## Point the anchor at a bone. Called by PlayerAppearance once the rig exists.
func configure(bone_name_override := HEAD_BONE) -> void:
	bone_name = bone_name_override


## Replace the head. Passing null clears the slot.
func set_head(piece: Node3D) -> void:
	if _head == piece:
		return
	_detach(_head)
	_head = piece
	if _head != null:
		add_child(_head)
	head_changed.emit(_head)


## Replace the hair. Passing null clears the slot.
func set_hair(piece: Node3D) -> void:
	if _hair == piece:
		return
	_detach(_hair)
	_hair = piece
	if _hair != null:
		add_child(_hair)
	hair_changed.emit(_hair)


## Instantiate and attach a head scene. Returns the new piece, or null.
func set_head_scene(scene: PackedScene) -> Node3D:
	if scene == null:
		return null
	var piece := scene.instantiate() as Node3D
	if piece == null:
		push_error("HeadAnchor: the head scene root is not a Node3D")
		return null
	set_head(piece)
	return piece


## Instantiate and attach a hair scene. Returns the new piece, or null.
func set_hair_scene(scene: PackedScene) -> Node3D:
	if scene == null:
		return null
	var piece := scene.instantiate() as Node3D
	if piece == null:
		push_error("HeadAnchor: the hair scene root is not a Node3D")
		return null
	set_hair(piece)
	return piece


func current_head() -> Node3D:
	return _head


func current_hair() -> Node3D:
	return _hair


func has_head() -> bool:
	return _head != null


## Detach both slots.
func clear() -> void:
	set_head(null)
	set_hair(null)


## Remove a piece deterministically.
##
## `free()` rather than `queue_free()`: swapping a head must be observable in the
## same frame (tests, and the next piece taking its place), and a queued deletion
## would leave two heads in the tree until the end of the frame.
static func _detach(piece: Node3D) -> void:
	if piece == null:
		return
	var parent := piece.get_parent()
	if parent != null:
		parent.remove_child(piece)
	piece.free()
