class_name ClubProfile
extends Resource
## A club: identity and kit colours. Squad and staff lists arrive in stage 10.

@export var id := ""
@export var display_name := ""
@export var short_name := ""
@export var primary_color := Color.WHITE
@export var secondary_color := Color.BLACK
@export var city := ""
@export var stadium_id := ""


static func from_dict(data: Dictionary) -> ClubProfile:
	var club := ClubProfile.new()
	club.id = String(data.get("id", ""))
	club.display_name = String(data.get("name", ""))
	club.short_name = String(data.get("short_name", ""))
	club.primary_color = Color.from_string(String(data.get("primary_color", "#ffffff")), Color.WHITE)
	club.secondary_color = Color.from_string(String(data.get("secondary_color", "#000000")), Color.BLACK)
	club.city = String(data.get("city", ""))
	club.stadium_id = String(data.get("stadium_id", ""))
	return club


func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": display_name,
		"short_name": short_name,
		"primary_color": "#" + primary_color.to_html(false),
		"secondary_color": "#" + secondary_color.to_html(false),
		"city": city,
		"stadium_id": stadium_id,
	}
