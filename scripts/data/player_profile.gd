class_name PlayerProfile
extends Resource
## Everything the game knows about a footballer, with no 3D model attached.
##
## This separation is the point: a player's identity, attributes and club live
## here, while the mesh, skeleton and animations are separate assets. Updating a
## rating or moving a player to another club must never require touching the
## character scene.

enum Foot { LEFT, RIGHT }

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
	profile.id = String(data.get("id", ""))
	profile.display_name = String(data.get("name", ""))
	profile.club_id = String(data.get("club_id", ""))
	profile.position = String(data.get("position", "CM"))
	profile.preferred_foot = Foot.LEFT if String(data.get("preferred_foot", "right")) == "left" else Foot.RIGHT

	var raw_attributes := data.get("attributes", {})
	var attribute_data: Dictionary = raw_attributes if raw_attributes is Dictionary else {}
	profile.attributes = PlayerAttributes.from_dict(attribute_data)

	profile.overall = int(data.get("overall", profile.attributes.average_rating()))
	return profile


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
