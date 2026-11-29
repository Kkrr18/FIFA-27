class_name PlayerProfile
extends Resource
## Everything the game knows about a footballer, with no 3D model attached.
##
## This separation is the point: a player's identity, attributes and club live
## here, while the mesh, skeleton and animations are separate assets. Updating a
## rating or moving a player to another club must never require touching the
## character scene.

enum Foot { LEFT, RIGHT }

## Loaded directly so `apply_dict` never depends on resolving the global class
## name of a sibling resource script.
const PlayerAttributesScript := preload("res://scripts/data/player_attributes.gd")

@export var id := ""
@export var display_name := ""
@export var club_id := ""
## Position code: GK, CB, LB, RB, DM, CM, AM, LW, RW, ST.
@export var position := "CM"
## Overall rating. Usually derived from the attributes, but stored so the data
## editor can override it.
@export var overall := 50
@export var preferred_foot: int = Foot.RIGHT
@export var attributes: PlayerAttributes


static func from_dict(data: Dictionary) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.apply_dict(data)
	return profile


## Fill this profile from a decoded JSON object.
##
## The attribute resource is created through a preloaded script rather than the
## global class name: the data layer is loaded early, and a static call through a
## class name resolves to a plain GDScript object in that context, which fails at
## runtime. A preloaded script and an instance call have no such ambiguity.
func apply_dict(data: Dictionary) -> void:
	id = String(data.get("id", ""))
	display_name = String(data.get("name", ""))
	club_id = String(data.get("club_id", ""))
	position = String(data.get("position", "CM"))
	preferred_foot = Foot.LEFT if String(data.get("preferred_foot", "right")) == "left" else Foot.RIGHT

	var raw_attributes := data.get("attributes", {})
	var attribute_data: Dictionary = raw_attributes if raw_attributes is Dictionary else {}
	var loaded: PlayerAttributes = PlayerAttributesScript.new()
	loaded.apply_dict(attribute_data)
	attributes = loaded

	overall = int(data.get("overall", attributes.average_rating()))


func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": display_name,
		"club_id": club_id,
		"position": position,
		"overall": overall,
		"attributes": attributes.to_dict(),
		"preferred_foot": "left" if preferred_foot == Foot.LEFT else "right",
	}
